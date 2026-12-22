import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData
import SwiftUI

/// What the full-screen "Are you up?" prompt shows: the active check and its words.
struct WakeUpPrompt: Identifiable, Equatable, Sendable {
    let check: ActiveWakeUpCheck
    let text: WakeUpPromptText

    var id: OccurrenceRef { check.ref }
}

/// Decides whether the "Are you up?" prompt is on screen (CHK-02), and answers it.
///
/// There is one rule and one function. The rule is BirdiCore's `activeWakeUpChecks`: a check is active from
/// the moment its alarm rings until its follow-up alarm rings, while it has no recorded answer. `evaluate()` runs
/// that rule and is the only place that sets `current`. It is called from every place that could change the
/// answer: a scene becoming active (a cold launch included), the end of every scheduler pass, a tap on the
/// notification, the two timers below, and after "I'm up" and "Not yet". Nothing remembers a tap, so tapping
/// the notification, opening Birdi by hand and a tap while Birdi is already open all end in the same place.
///
/// It holds `services` weakly like `TimeZoneChangeCoordinator`, never awaits inside `evaluate`, and never
/// calls `resyncAll` (the scheduler calls `evaluate` from inside a pass, so waiting on a pass would wait on
/// itself).
///
/// Two timers keep the prompt in step with the clock while Birdi stays open. The end timer closes a prompt
/// when its follow-up alarm rings, so "I'm up" is never offered for a check whose follow-up already rang. The
/// start timer opens the prompt when a check's alarm rings, so a person who has Birdi in the
/// foreground and never sees the notification (Do Not Disturb, for one) still gets asked. Both only call `evaluate()`.
@MainActor
@Observable
final class WakeUpPromptCoordinator {
    /// How the coordinator waits for a moment to arrive. Tests inject one they control.
    typealias Sleeper = @Sendable (TimeInterval) async -> Void

    /// The prompt to show, or nil. Set only by `evaluate()`.
    private(set) var current: WakeUpPrompt?
    /// True while Alarms Home has its editor or Settings sheet open. It delays the cover and nothing else, so
    /// `current` stays the one thing the rule decides.
    private(set) var homeSheetIsOpen = false
    /// True while the Bedside Mode or Active Alarm cover is on screen. Like the Home sheet it delays the
    /// prompt and nothing else.
    private(set) var coverBlocked = false

    /// The timer that closes the prompt at its follow-up time. Tests read it.
    @ObservationIgnored private(set) var expiryTask: Task<Void, Never>?
    /// The timer that opens the prompt at the next ring time while no prompt shows. Tests read it.
    @ObservationIgnored private(set) var startTask: Task<Void, Never>?

    @ObservationIgnored private weak var services: AppServices?
    @ObservationIgnored private let locale: Locale
    @ObservationIgnored private let sleep: Sleeper
    /// Checks the user set aside with "Not yet", or answered, in this foreground session. Cleared when Birdi
    /// goes to the background, and per check by a new tap on its notification.
    @ObservationIgnored private var snoozed: Set<OccurrenceRef> = []
    @ObservationIgnored private var isConfirming = false
    @ObservationIgnored private var armed: ArmedTimer?

    private struct ArmedTimer: Equatable {
        var isExpiry: Bool
        var moment: Date
    }

    init(
        services: AppServices,
        locale: Locale = .autoupdatingCurrent,
        sleep: @escaping Sleeper = WakeUpPromptCoordinator.systemSleep
    ) {
        self.services = services
        self.locale = locale
        self.sleep = sleep
    }

    /// Waits on the system clock. A cancelled wait returns early, and the caller checks for the cancel.
    nonisolated static let systemSleep: Sleeper = { seconds in
        try? await Task.sleep(for: .seconds(seconds))
    }

    /// True when the cover should be on screen: there is a prompt, no Home sheet is open, and no Bedside Mode
    /// or Active Alarm cover is up. The prompt waits for that cover and appears after it closes (research
    /// decision D6), so two full-screen covers never stack.
    var isPresentable: Bool { current != nil && !homeSheetIsOpen && !coverBlocked }

    // MARK: The one rule

    /// Runs the rule and sets `current`. It keeps the prompt that is showing while its check stays active,
    /// otherwise shows the first active check that was not set aside, otherwise nothing. Evaluating twice
    /// with no change leaves `current` equal.
    ///
    /// `preferring` is for a tap on a notification: when that check is active it is the one shown, even if
    /// another is showing, because the person asked for that one. It is used for this call only and kept
    /// nowhere, so a tap on a check that is not active shows nothing new.
    func evaluate(preferring tapped: OccurrenceRef? = nil) {
        guard let services else { return }
        let now = services.scheduler.now()
        let calendar = services.scheduler.calendar()
        let alarms = (try? services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>())) ?? []
        let specs = alarms.map(\.spec)
        let entries = services.scheduler.scheduledEntries()
        let handled = services.scheduler.handledProvider()
        let active = activeWakeUpChecks(entries: entries, specs: specs, handled: handled, now: now)

        let chosen: ActiveWakeUpCheck?
        if let tapped, let match = active.first(where: { $0.ref == tapped }) {
            chosen = match
        } else if let showing = current?.check, active.contains(showing), !snoozed.contains(showing.ref) {
            chosen = showing
        } else {
            chosen = active.first { !snoozed.contains($0.ref) }
        }

        var next: WakeUpPrompt?
        if let chosen {
            let label = alarms.first { $0.id == chosen.alarmID }?.label ?? ""
            next = WakeUpPrompt(
                check: chosen,
                text: WakeUpPromptText.make(
                    label: label,
                    ring: chosen.originalFireDate,
                    followUp: chosen.followUpAt,
                    calendar: calendar,
                    locale: locale
                )
            )
        }
        if next != current {
            current = next
        }

        // The end of the prompt when one shows, otherwise the start of the next window.
        let wanted: ArmedTimer?
        if let next {
            wanted = ArmedTimer(isExpiry: true, moment: next.check.followUpAt)
        } else if let start = nextWakeUpCheckStart(entries: entries, specs: specs, handled: handled, now: now) {
            wanted = ArmedTimer(isExpiry: false, moment: start)
        } else {
            wanted = nil
        }
        arm(wanted, now: now)
    }

    // MARK: Triggers

    /// A scene that becomes active asks the rule again. A cold launch gets here once the scene is up, so no
    /// pending state is kept for it. Going to the background starts a new foreground session: checks set
    /// aside with "Not yet" are offered again the next time Birdi comes forward. `.inactive` changes nothing,
    /// so pulling down Control Center does not bring a set-aside check back.
    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            evaluate()
        case .background:
            snoozed.removeAll()
        default:
            break
        }
    }

    /// The notification body was tapped. It confirms nothing and keeps no state about the tap: it clears the
    /// "Not yet" mark of that one check, then asks the rule, which shows the prompt when the check is active
    /// and nothing when the tap is stale. The delegate calls this for Birdi already in the foreground, where
    /// no scene change would run the rule (D-08: it never asks for notification permission).
    func notificationTapped(_ payload: WakeUpCheckPayload) {
        let ref = OccurrenceRef(alarmID: payload.alarmID, originalFireDate: payload.originalFireDate)
        snoozed.remove(ref)
        evaluate(preferring: ref)
    }

    /// Alarms Home reports whether its editor or Settings sheet is open. The cover waits for the sheet to
    /// close, so an unsaved editor draft is never closed from under the user.
    func setHomeSheetOpen(_ open: Bool) {
        guard homeSheetIsOpen != open else { return }
        homeSheetIsOpen = open
    }

    /// The Bedside Mode or Active Alarm cover opened or closed. While it is up the prompt waits. When it
    /// closes the rule runs again, because the follow-up alarm may have rung while the cover was showing.
    func setCoverBlocked(_ blocked: Bool) {
        guard coverBlocked != blocked else { return }
        coverBlocked = blocked
        if !blocked {
            evaluate()
        }
    }

    // MARK: Answers

    /// "I'm up": confirms the current check exactly as the notification button does. Confirm keeps all its
    /// own guards (T-01-26), and this adds none and removes none. A second call while one runs does nothing.
    func confirmCurrent() async {
        guard !isConfirming, let prompt = current, let services else { return }
        isConfirming = true
        defer { isConfirming = false }
        // Set aside first, so a confirmation that is refused (for instance the check was just answered
        // elsewhere) cannot leave the prompt stuck on screen.
        snoozed.insert(prompt.check.ref)
        await services.wakeUpChecks.confirm(
            WakeUpCheckPayload(alarmID: prompt.check.alarmID, originalFireDate: prompt.check.originalFireDate)
        )
        evaluate()
    }

    /// "Not yet": closes the prompt and cancels nothing. The follow-up alarm stays scheduled and rings, no
    /// record is written, and every check that is active now is set aside for this foreground session, so
    /// nothing loops. It comes back after Birdi has been in the background, or after a new tap on that
    /// check's notification.
    func notYet() {
        guard let services else { return }
        let alarms = (try? services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>())) ?? []
        let active = activeWakeUpChecks(
            entries: services.scheduler.scheduledEntries(),
            specs: alarms.map(\.spec),
            handled: services.scheduler.handledProvider(),
            now: services.scheduler.now()
        )
        snoozed.formUnion(active.map(\.ref))
        if let showing = current?.check.ref {
            snoozed.insert(showing)
        }
        evaluate()
    }

    // MARK: Timers

    /// Keeps exactly one timer armed for `wanted`, replacing the old one when the moment or the kind changes
    /// and cancelling it when there is nothing to wait for.
    private func arm(_ wanted: ArmedTimer?, now: Date) {
        guard wanted != armed else { return }
        expiryTask?.cancel()
        expiryTask = nil
        startTask?.cancel()
        startTask = nil
        armed = wanted
        guard let wanted else { return }

        let seconds = max(1, wanted.moment.timeIntervalSince(now))
        let sleep = self.sleep
        let task = Task { @MainActor [weak self] in
            await sleep(seconds)
            guard !Task.isCancelled, let self else { return }
            // Forget this timer first, so the evaluation below arms a fresh one if the wake came early.
            self.armed = nil
            self.expiryTask = nil
            self.startTask = nil
            self.evaluate()
        }
        if wanted.isExpiry {
            expiryTask = task
        } else {
            startTask = task
        }
    }
}

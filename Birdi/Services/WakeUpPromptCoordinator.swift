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
/// its notification time until its follow-up alarm rings, while it has no recorded answer. `evaluate()` runs
/// that rule and is the only place that sets `current`. It is called from every place that could change the
/// answer: a scene becoming active (a cold launch included), the end of every scheduler pass, a tap on the
/// notification, and after "I'm up". Nothing remembers a tap, so tapping the notification, opening Birdi by
/// hand and a tap while Birdi is already open all end in the same place.
///
/// It holds `services` weakly like `TimeZoneChangeCoordinator`, never awaits inside `evaluate`, and never
/// calls `resyncAll` (the scheduler calls `evaluate` from inside a pass, so waiting on a pass would wait on
/// itself).
@MainActor
@Observable
final class WakeUpPromptCoordinator {
    /// How the coordinator waits for a moment to arrive. Tests inject one they control.
    typealias Sleeper = @Sendable (TimeInterval) async -> Void

    /// The prompt to show, or nil. Set only by `evaluate()`.
    private(set) var current: WakeUpPrompt?

    @ObservationIgnored private weak var services: AppServices?
    @ObservationIgnored private let locale: Locale
    @ObservationIgnored private let sleep: Sleeper
    /// Checks the user answered in this foreground session, so a confirmation that was refused cannot leave
    /// the prompt stuck.
    @ObservationIgnored private var snoozed: Set<OccurrenceRef> = []
    @ObservationIgnored private var isConfirming = false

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

    /// True when the prompt should be on screen.
    var isPresentable: Bool { current != nil }

    // MARK: The one rule

    /// Runs the rule and sets `current`. It keeps the prompt that is showing while its check stays active,
    /// otherwise shows the first active check that was not set aside, otherwise nothing. Evaluating twice
    /// with no change leaves `current` equal.
    func evaluate() {
        guard let services else { return }
        let now = services.scheduler.now()
        let calendar = services.scheduler.calendar()
        let alarms = (try? services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>())) ?? []
        let active = activeWakeUpChecks(
            entries: services.scheduler.scheduledEntries(),
            specs: alarms.map(\.spec),
            handled: services.scheduler.handledProvider(),
            now: now
        )

        let chosen: ActiveWakeUpCheck?
        if let showing = current?.check, active.contains(showing), !snoozed.contains(showing.ref) {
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
    }

    // MARK: Triggers

    /// A scene that becomes active asks the rule again. A cold launch gets here once the scene is up, so no
    /// pending state is kept for it.
    func handleScenePhase(_ phase: ScenePhase) {
        if phase == .active {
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
}

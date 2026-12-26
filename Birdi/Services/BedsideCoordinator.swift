import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData
import SwiftUI

/// The alarm that is ringing, as the Active Alarm view needs it (ACT-04, D-10).
struct ActiveAlarmInfo: Equatable {
    /// The id AlarmKit knows the ringing alarm by, which `stop(id:)` takes.
    var alarmKitID: UUID
    /// Birdi's own alarm id.
    var alarmID: UUID
    /// The words for the heading: the alarm's label, or "Alarm".
    var label: String
    var fireDate: Date
    var kind: OccurrenceKind
    /// The unfinished Heavy Sleeper challenge of this alarm. With one, only finishing it ends the alarm.
    var challenge: ChallengeSession?
}

/// What has Birdi's screen: Bedside Mode, or a ringing alarm. The Active Alarm is shown in a window of its own
/// (`ActiveAlarmWindow`), above the Bedside cover and everything else.
enum BedsideRoute: Identifiable, Equatable {
    case bedside
    case activeAlarm(ActiveAlarmInfo)
    /// A Heavy Sleeper challenge. It outlives the ring, and `ChallengeCoordinator` says what it shows.
    case challenge

    var id: String {
        switch self {
        case .bedside: "bedside"
        case .activeAlarm(let info): "activeAlarm-\(info.alarmKitID.uuidString)"
        case .challenge: "challenge"
        }
    }
}

/// Starts and ends Bedside Mode, and owns the one session. The root cover follows `session`, and the Active
/// Alarm window follows `route` (BED-01, ACT-04).
///
/// Like `WakeUpPromptCoordinator`, it holds `services` weakly. The session reports its own end through
/// `onExit`, and that is the only place that clears `session`, so a swipe, the app going to the background and a
/// dismissal by the system all end in the same state. The same goes for a `.bedside` route; an Active Alarm
/// route is cleared by Slide to Wake and by the ring ending, not by anything that happens to the Bedside cover.
@MainActor
@Observable
final class BedsideCoordinator {
    /// Where the Home notice is kept, so someone who finds the phone locked in the morning still sees why.
    static let noticeKey = "birdi.bedside.notice"

    /// Why Bedside Mode ended on its own, for the banner on Alarms Home, or nil. It stays until the person
    /// dismisses it or starts Bedside Mode again, also across a relaunch.
    private(set) var notice: BedsideNotice?
    /// The entry alert to show, or nil. Set by `requestStart` when something has to be said before Bedside Mode
    /// starts (D-07, D-15).
    private(set) var entryAlert: BedsideEntryGate?
    /// What has the screen, or nil. Set when a session starts and ends, when a followed alarm starts and stops
    /// ringing, and by Slide to Wake. Always assigned through `setRoute(_:)`.
    private(set) var route: BedsideRoute?
    /// The running session, or nil.
    private(set) var session: BedsideSession?
    /// The AlarmKit id of the alarm that is ringing now, or nil. Set when a followed alarm starts alerting and
    /// cleared when it stops, whether or not Bedside Mode is running (plan 02-08 reads it).
    private(set) var ringingAlarmID: UUID?
    /// The AlarmKit id of the alarm the running session waits for, or nil. It is cached from the scheduler's
    /// entries at start and refreshed while the occurrence is still scheduled, because a resync can re-create
    /// the AlarmKit alarm under a new id.
    private(set) var bedsideTargetID: UUID?

    @ObservationIgnored private weak var services: AppServices?
    @ObservationIgnored private let environment: BedsideEnvironment
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var ringTracker = RingTracker()
    @ObservationIgnored private var pendingStart: PendingStart?

    /// A start that waits for the person to answer its alerts. `gates` begins with the one on screen.
    private struct PendingStart {
        let alarmID: UUID
        let fireDate: Date
        var gates: [BedsideEntryGate]
    }

    init(services: AppServices, environment: BedsideEnvironment, defaults: UserDefaults) {
        self.services = services
        self.environment = environment
        self.defaults = defaults
        // A stored value that does not decode counts as no notice.
        self.notice = defaults.string(forKey: Self.noticeKey).flatMap(BedsideNotice.init(rawValue:))
    }

    /// Enters Bedside Mode at once, even when the alarm is hours away (D-04). Returns false when it did not
    /// start: a session is already running, or there is no foreground screen to dim.
    @discardableResult
    func start(alarmID: UUID, fireDate: Date) -> Bool {
        guard session == nil else { return false }
        // A value left behind by a killed run, or by an exit off the foreground, is the real brightness. Give it
        // back before saving a new one, or this run would save the dark screen as the brightness to restore.
        recoverIfNeeded()
        let next = BedsideSession(
            alarmID: alarmID,
            fireDate: fireDate,
            services: services,
            environment: environment,
            defaults: defaults,
            onExit: { [weak self] reason in self?.sessionEnded(reason) }
        )
        guard next.enter() else { return false }
        setNotice(nil)
        // Started under a ring that is already showing: no sound over AlarmKit's tone (D-14).
        if ringingAlarmID != nil {
            next.stopAudio()
        }
        session = next
        bedsideTargetID = scheduledTargetID(alarmID: alarmID, fireDate: fireDate)
        // A ring that is already showing keeps its Active Alarm: Bedside Mode starts underneath it.
        if activeAlarmInfo == nil, route != .challenge {
            setRoute(.bedside)
        }
        return true
    }

    // MARK: Entry gates (D-07, D-15)

    /// The Start Bedside Mode button. Starts at once when there is nothing to say, and otherwise holds the start
    /// and sets `entryAlert` to the first alert.
    func requestStart(alarmID: UUID, fireDate: Date) {
        guard session == nil else { return }
        cancelEntryAlert()
        let gates = BedsideEntry.gates(
            battery: readBattery(),
            outputVolume: environment.readOutputVolume(),
            hasPreAlarmSound: hasPreAlarmSound(alarmID: alarmID)
        )
        guard let first = gates.first else {
            start(alarmID: alarmID, fireDate: fireDate)
            return
        }
        pendingStart = PendingStart(alarmID: alarmID, fireDate: fireDate, gates: gates)
        entryAlert = first
    }

    /// The person chose to go on. Shows the next alert, or starts after the last one. A refusal never starts.
    func confirmEntryAlert() {
        guard var pending = pendingStart, let shown = pending.gates.first, shown != .refuseLowBattery else {
            cancelEntryAlert()
            return
        }
        pending.gates.removeFirst()
        if let next = pending.gates.first {
            pendingStart = pending
            entryAlert = next
        } else {
            cancelEntryAlert()
            start(alarmID: pending.alarmID, fireDate: pending.fireDate)
        }
    }

    /// Drops the pending start. Nothing on the device has been changed yet.
    func cancelEntryAlert() {
        pendingStart = nil
        entryAlert = nil
    }

    /// The battery now. Monitoring is on only for the read; a session that starts turns it on again. Only
    /// called with no session, so it never turns off a running session's monitoring.
    private func readBattery() -> BatteryReading {
        environment.battery.start()
        defer { environment.battery.stop() }
        return environment.battery.read()
    }

    private func hasPreAlarmSound(alarmID: UUID) -> Bool {
        guard let services,
            let alarm = BedsideSession.alarm(id: alarmID, in: services.container.mainContext)
        else { return false }
        return BedsideSession.preAlarmSoundURL(for: alarm, catalog: services.catalog) != nil
    }

    /// Takes the Home banner down for good.
    func dismissNotice() {
        setNotice(nil)
    }

    private func setNotice(_ value: BedsideNotice?) {
        notice = value
        if let value {
            defaults.set(value.rawValue, forKey: Self.noticeKey)
        } else {
            defaults.removeObject(forKey: Self.noticeKey)
        }
    }

    /// Ends Bedside Mode for `reason`. The session restores the screen and calls back to clear the route.
    func exitBedside(_ reason: BedsideExitReason) {
        if let session {
            session.exit(reason)
        } else {
            setRoute(nil)
        }
    }

    /// The system took the Bedside cover down (the binding's setter got nil). That ends a running session like a
    /// swipe up. An Active Alarm stays, because it is not in that cover: SwiftUI can also call this when a
    /// session ended by itself, for a low battery for example, while another alarm still rings. So this never
    /// goes through `exitBedside` without a session, which would clear any route.
    func coverDismissed() {
        session?.exit(.swipeUp)
        if route == .bedside {
            setRoute(nil)
        }
    }

    /// The alarm the Active Alarm view shows, or nil when the route is anything else.
    private var activeAlarmInfo: ActiveAlarmInfo? {
        if case .activeAlarm(let info)? = route { return info }
        return nil
    }

    /// The one place `route` is assigned. The "Are you up?" prompt waits while Bedside Mode or the Active Alarm
    /// is showing and appears once it closes (research decision D6, T-02-21).
    private func setRoute(_ next: BedsideRoute?) {
        route = next
        services?.wakeUpPrompts.setCoverBlocked(next != nil)
    }

    // MARK: The challenge

    /// True while a Bedside session keeps the screen on.
    var holdsScreen: Bool {
        guard let session else { return false }
        return !session.isSuspended
    }

    /// The challenge takes the screen. Bedside Mode stays under it, silent and at full brightness.
    func showChallenge() {
        session?.stopAudio()
        session?.holdFullBrightness()
        setRoute(.challenge)
    }

    /// The challenge went away without being finished, for one when permission was turned off.
    func hideChallenge() {
        guard route == .challenge else { return }
        setRoute(session == nil ? nil : .bedside)
    }

    /// The done or end screen was closed, which ends Bedside Mode too.
    func endAfterChallenge() {
        session?.exit(.alarmStopped)
        if route == .challenge { setRoute(nil) }
    }

    // MARK: Scene phase and recovery

    /// What the scene does to Bedside Mode. Going to the background suspends it, call or no call (D-25): the
    /// screen and auto-lock are given back, so a phone left in another app never keeps a black, wake-locked
    /// screen, the sound is held, and the session resumes if Birdi returns before the alarm time. Only a swipe
    /// up, or one of the other exits, ends it. A scene that only turns inactive keeps it running: an incoming
    /// call banner, Control Center and Notification Center all make the scene inactive, and Bedside Mode must
    /// survive them. The brightness alone is given back there, and the screen dims again when the scene is
    /// active (D-23). A scene becoming active with no session finishes a restore that was not confirmed, from
    /// an exit off the foreground or from a killed run.
    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background:
            // With no session an Active Alarm stays up for as long as its alarm rings.
            session?.suspend()
        case .inactive:
            session?.lendBrightness()
        case .active:
            if let session {
                if session.isSuspended {
                    resumeIfSuspended(session)
                } else {
                    session.takeBrightnessBack()
                }
            } else {
                recoverIfNeeded()
            }
        @unknown default:
            break
        }
    }

    private func resumeIfSuspended(_ session: BedsideSession) {
        guard session.isSuspended, let services else { return }
        if services.scheduler.now() < session.fireDate {
            session.resume()
        } else {
            exitBedside(.background)
        }
    }

    /// Restores and clears a saved brightness that was never confirmed as restored: Bedside Mode ended off the
    /// foreground, or Birdi was killed while it was on (D-08, D-23). It does nothing while a session is running,
    /// because that session owns the saved value.
    func recoverIfNeeded() {
        guard session == nil else { return }
        BedsideSession.recoverSavedBrightness(screen: environment.screen, defaults: defaults)
    }

    // MARK: The alarm ringing and stopping (ACT-04, D-12)

    /// Follows AlarmKit's live alarms. The scheduler calls it on every update through `ringObserver`.
    ///
    /// It watches Birdi's own scheduled alarms and nothing else: the AlarmKit Lab's alarms are taken out, and
    /// an id that is not a target never produces an event (T-02-12). When the alarm Bedside Mode waits for
    /// stops ringing, however it was stopped (Birdi, AlarmKit's banner, the Lock Screen), Bedside Mode ends
    /// and gives the screen back. An alarm that vanishes after its fire time without Birdi ever seeing it
    /// alert counts as stopped too, so a missed update cannot strand a black, wake-locked screen (T-02-13).
    func handleLive(_ live: [LiveAlarm]) {
        guard let services else { return }
        let entries = services.scheduler.scheduledEntries()
        if let session, let current = Self.primaryID(in: entries, alarmID: session.alarmID, fireDate: session.fireDate) {
            bedsideTargetID = current
        }

        var targets: [UUID: Date] = [:]
        // A backup cancelled for the pause, or of a finished challenge, never rings: its time passing is no
        // end of a ring.
        let lab = services.labRegistry.ids
        let silent = services.challenges.silentIDs(in: entries)
        for entry in entries where !lab.contains(entry.alarmKitID) && !silent.contains(entry.alarmKitID) {
            targets[entry.alarmKitID] = entry.occurrence.fireDate
        }
        if let session, let target = bedsideTargetID, targets[target] == nil,
            !services.labRegistry.ids.contains(target)
        {
            targets[target] = session.fireDate
        }

        for event in ringTracker.ingest(live, targets: targets, now: services.scheduler.now()) {
            switch event {
            case .began(let id):
                ringingAlarmID = id
                // Before anything else: the pre-alarm sound must never cover AlarmKit's tone (D-14).
                session?.stopAudio()
                showActiveAlarm(for: id, entries: entries)
            case .ended(let id):
                if ringingAlarmID == id {
                    ringingAlarmID = nil
                }
                // The ring of an unfinished challenge ends nothing: the challenge takes over (HS-14).
                if let info = activeAlarmInfo, info.alarmKitID == id, let shown = info.challenge,
                    services.challenges.session(for: shown.ref) != nil
                {
                    services.challenges.ringEnded()
                    continue
                }
                if route == .challenge { continue }
                if id == bedsideTargetID, session != nil {
                    exitBedside(.alarmStopped)
                } else if !live.contains(where: { $0.state == .alerting && !services.labRegistry.ids.contains($0.id) }) {
                    // Another alarm's ring is over and nothing else is ringing.
                    session?.restartAudio()
                }
                // Whoever stopped it (Birdi, AlarmKit's banner, the Lock Screen), the view closes without
                // waiting for the slide (D-12). If Bedside Mode is still running, because the alarm that rang
                // was not the one it waits for, the route goes back to it: a dimmed phone that cannot lock
                // is never left with no screen.
                if activeAlarmInfo?.alarmKitID == id {
                    setRoute(session == nil ? nil : .bedside)
                }
            }
        }
    }

    /// A followed alarm started ringing: the Active Alarm takes the screen, in Bedside Mode or not (D-10).
    /// The session, if there is one, keeps running underneath. An alarm Birdi cannot describe (no scheduled
    /// entry, and it is not the Bedside target either) is still tracked but opens nothing.
    private func showActiveAlarm(for id: UUID, entries: [ScheduledOccurrence]) {
        guard let services else { return }
        let alarmID: UUID
        let fireDate: Date
        let kind: OccurrenceKind
        var challenge: ChallengeSession?
        // A challenge that is on screen stays there while its alarm rings.
        if route == .challenge, case .challenge? = services.challenges.screen { return }
        if let entry = entries.first(where: { $0.alarmKitID == id }) {
            alarmID = entry.occurrence.alarmID
            kind = entry.occurrence.kind
            challenge = services.challenges.session(for: entry.occurrence.ref)
            // A backup or check of a challenge shows the time of its alarm.
            fireDate = challenge?.alarmTime ?? entry.occurrence.fireDate
        } else if let session, id == bedsideTargetID {
            alarmID = session.alarmID
            fireDate = session.fireDate
            kind = .primary
        } else {
            return
        }
        let alarms = (try? services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>())) ?? []
        let label = ActiveAlarmText.label(alarms.first { $0.id == alarmID }?.label)
        setRoute(
            .activeAlarm(
                ActiveAlarmInfo(
                    alarmKitID: id, alarmID: alarmID, label: label, fireDate: fireDate, kind: kind,
                    challenge: challenge))
        )
    }

    /// What the challenge screen is drawn from.
    var challengeParts: (coordinator: ChallengeCoordinator, environment: ChallengeEnvironment)? {
        guard let services else { return nil }
        return (services.challenges, services.challengeEnvironment)
    }

    /// Start challenge on the ringing screen. The last ring may run past the deadline (D-17); then there is no
    /// challenge left and the ring just stops.
    func startChallenge() async {
        guard let services else { return }
        services.challenges.startChallenge()
        if services.challenges.screen == nil {
            await slideToWake()
        }
    }

    /// Slide to Wake was completed (D-11, BED-02): stop the ring through AlarmKit, give the screen back and
    /// close the Active Alarm and Bedside Mode. It only ever stops the alarm the route carries, which came from a Birdi alarm that was
    /// seen alerting (T-02-20). Called with no Active Alarm showing, it does nothing.
    func slideToWake() async {
        guard let services, let info = activeAlarmInfo else { return }
        if let shown = info.challenge, services.challenges.session(for: shown.ref) != nil { return }
        await services.engine.stop(id: info.alarmKitID)
        exitBedside(.slideToWake)
        setRoute(nil)
        // Stopping a fixed one-shot deletes it in AlarmKit, so plan the alarm that takes its place.
        Task { await services.scheduler.resyncAll(reason: .alarmEvent) }
    }

    /// The AlarmKit id of the primary entry for this occurrence, if the scheduler holds one.
    private func scheduledTargetID(alarmID: UUID, fireDate: Date) -> UUID? {
        guard let services else { return nil }
        return Self.primaryID(in: services.scheduler.scheduledEntries(), alarmID: alarmID, fireDate: fireDate)
    }

    private static func primaryID(in entries: [ScheduledOccurrence], alarmID: UUID, fireDate: Date) -> UUID? {
        entries.first {
            $0.occurrence.kind == .primary && $0.occurrence.alarmID == alarmID && $0.occurrence.fireDate == fireDate
        }?.alarmKitID
    }

    /// The session's end clears its own route and, when Bedside Mode ended on its own, leaves a notice on Home
    /// saying why (T-02-28). An Active Alarm that is showing stays: it closes by Slide to Wake or when the ring
    /// ends.
    private func sessionEnded(_ reason: BedsideExitReason) {
        switch reason {
        case .lowBattery: setNotice(.pausedForBattery)
        case .alarmChanged: setNotice(.alarmChanged)
        case .swipeUp, .imUp, .slideToWake, .alarmStopped, .background: break
        }
        session = nil
        bedsideTargetID = nil
        if route == .bedside {
            setRoute(nil)
        }
    }
}

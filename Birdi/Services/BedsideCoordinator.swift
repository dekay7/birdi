import BirdiCore
import Foundation
import Observation
import SwiftUI

/// What the root Bedside cover shows. Plan 02-08 adds `.activeAlarm`.
enum BedsideRoute: Identifiable, Equatable {
    case bedside

    var id: String {
        switch self {
        case .bedside: "bedside"
        }
    }
}

/// Starts and ends Bedside Mode, and owns the one session. The root cover follows `route` (BED-01).
///
/// Like `WakeUpPromptCoordinator`, it holds `services` weakly. The session reports its own end through
/// `onExit`, and that is the only place that clears `session` and `route`, so a swipe, the app going to the
/// background and a dismissal by the system all end in the same state.
@MainActor
@Observable
final class BedsideCoordinator {
    /// The cover to show, or nil. Set only when a session starts and when it ends.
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

    init(services: AppServices, environment: BedsideEnvironment, defaults: UserDefaults) {
        self.services = services
        self.environment = environment
        self.defaults = defaults
    }

    /// Enters Bedside Mode at once, even when the alarm is hours away (D-04). Returns false when it did not
    /// start: a session is already running, or there is no foreground screen to dim.
    @discardableResult
    func start(alarmID: UUID, fireDate: Date) -> Bool {
        guard session == nil else { return false }
        // A value left behind by a killed run is the real brightness. Give it back before saving a new one,
        // or this run would save the dark screen as the brightness to restore.
        recoverIfNeeded()
        let next = BedsideSession(
            alarmID: alarmID,
            fireDate: fireDate,
            services: services,
            environment: environment,
            defaults: defaults,
            onExit: { [weak self] _ in self?.sessionEnded() }
        )
        guard next.enter() else { return false }
        session = next
        bedsideTargetID = scheduledTargetID(alarmID: alarmID, fireDate: fireDate)
        route = .bedside
        return true
    }

    /// Ends Bedside Mode for `reason`. The session restores the screen and calls back to clear the route.
    func exitBedside(_ reason: BedsideExitReason) {
        if let session {
            session.exit(reason)
        } else {
            route = nil
        }
    }

    // MARK: Scene phase and recovery

    /// What the scene does to Bedside Mode. Going to the background ends it, so a phone left in another app
    /// never keeps a black, wake-locked screen (user decision D4). A scene that only turns inactive keeps it
    /// running: an incoming call banner, Control Center and Notification Center all make the scene inactive,
    /// and Bedside Mode must survive them (plan 02-09 needs it alive for AUD-03). A scene becoming active
    /// with no session gives back a brightness a killed run left behind.
    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background:
            exitBedside(.background)
        case .active:
            if session == nil {
                recoverIfNeeded()
            }
        default:
            break
        }
    }

    /// Restores and clears the brightness a Bedside Mode that never exited saved (Birdi was killed, D-08). It
    /// does nothing while a session is running, because that session owns the saved value.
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
        for entry in entries where !services.labRegistry.ids.contains(entry.alarmKitID) {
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
            case .ended(let id):
                if ringingAlarmID == id {
                    ringingAlarmID = nil
                }
                if id == bedsideTargetID, session != nil {
                    exitBedside(.alarmStopped)
                }
            }
        }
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

    private func sessionEnded() {
        session = nil
        route = nil
        bedsideTargetID = nil
    }
}

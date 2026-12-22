import Foundation

/// Turns AlarmKit's live alarm updates into "this alarm started ringing" and "this alarm stopped ringing"
/// (ACT-04, D-12). It is pure: the caller passes the live set, the alarms it cares about and the moment, and
/// nothing here reads a clock.
///
/// An alarm counts as ringing from the first update that shows it `.alerting` until the first update that
/// shows it anything else or nothing at all. That covers Birdi's own Stop, AlarmKit's banner and the Lock
/// Screen alike, because all of them end with the alarm leaving the alerting state.
///
/// One gap is closed on purpose: AlarmKit can report an alarm gone without Birdi ever having seen it alerting
/// (the alert arrives about a second after the fire time, and an update can be missed). So a target that is
/// absent at or after its fire date, and that never alerted, still ends once. Absent before the fire date is
/// an I'm Up or a cancel and is not a ring.
public struct RingTracker: Sendable {
    public enum Event: Equatable, Sendable {
        case began(UUID)
        case ended(UUID)
    }

    /// Alarms seen alerting that have not stopped yet. The id need not stay a target: the scheduler's resync
    /// drops the entry about a second after the ring ends, and the end must still be reported.
    private var alerting: Set<UUID> = []
    /// Targets already reported as ended, so a repeat update cannot report them twice.
    private var ended: Set<UUID> = []

    public init() {}

    /// Folds one live update in and returns what changed, sorted by id string so the order is stable.
    ///
    /// - Parameters:
    ///   - live: everything AlarmKit currently reports.
    ///   - targets: the alarms to follow, AlarmKit id to fire date. Anything else that alerts is ignored.
    ///   - now: the moment of this update.
    public mutating func ingest(_ live: [LiveAlarm], targets: [UUID: Date], now: Date) -> [Event] {
        var states: [UUID: LiveAlarmState] = [:]
        for alarm in live { states[alarm.id] = alarm.state }
        var events: [(id: UUID, event: Event)] = []

        // Targets that are alerting for the first time, or again after they ended.
        for (id, _) in targets where states[id] == .alerting && !alerting.contains(id) {
            alerting.insert(id)
            ended.remove(id)
            events.append((id, .began(id)))
        }

        // Alarms seen alerting that are no longer alerting.
        for id in alerting where states[id] != .alerting {
            alerting.remove(id)
            ended.insert(id)
            events.append((id, .ended(id)))
        }

        // Targets that vanished at or after their fire date without Birdi ever seeing them alert.
        for (id, fireDate) in targets where states[id] == nil && now >= fireDate {
            if !alerting.contains(id), ended.insert(id).inserted {
                events.append((id, .ended(id)))
            }
        }

        // Forget ended targets once they are no longer followed, so the set cannot grow without bound.
        ended = ended.filter { targets[$0] != nil }

        return events
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .map(\.event)
    }
}

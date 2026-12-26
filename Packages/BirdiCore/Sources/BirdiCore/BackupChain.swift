import Foundation

// The backup alarms of a Heavy Sleeper occurrence (HS-09, HS-12, DEC-02): which exist, how many, and which one is cancelled. Pure: the
// caller passes every date.

/// One occurrence that may have a chain.
public struct ChainSource: Sendable, Equatable {
    public var ref: OccurrenceRef
    /// Backups start after this: the alarm time, or the Wake-Up Check of a finished challenge (D-18).
    public var startAfter: Date
    /// Slots already cancelled while the user was busy. They are never scheduled again.
    public var cancelled: [Date]
    /// Its challenge is unfinished now, so its chain comes first.
    public var isActive: Bool

    public init(ref: OccurrenceRef, startAfter: Date, cancelled: [Date], isActive: Bool) {
        self.ref = ref
        self.startAfter = startAfter
        self.cancelled = cancelled
        self.isActive = isActive
    }
}

public enum BackupChain {
    public static let spacing: TimeInterval = 60
    /// HS-09 says "to T+30". D-17 refines that: nothing starts at or after T+30 min, so the last slot is T+29.
    public static let count = 29
    /// Chains for this many occurrences exist at once: AlarmKit's room is limited.
    public static let maxChains = 3
    /// Two AlarmKit alarms closer than this may silence each other.
    public static let collisionDistance: TimeInterval = 30

    /// Rings stay paused while the last progress is fresher than this at the time of a slot (D-01).
    public static let quiet: TimeInterval = 60
    /// How long before it is due a backup is cancelled. The cancel-lead probe (P5 of 03-PROBE) has not been
    /// run, so this is the planned value and not a measured one.
    public static let lead: TimeInterval = 10

    /// The backup to cancel now, or nil. Call about once a second while the challenge is on screen, and after
    /// each attempt. It is only ever the nearest one, when it is at most `lead` away and the user was busy less
    /// than `quiet` before it.
    ///
    /// Birdi does not cancel the chain and schedule a later one (D-01): AlarmKit has no atomic swap, and a kill
    /// in between would leave no backup at all. The cost is that rings resume 1 to 2 minutes after progress
    /// stops (D-16).
    public static func nextToCancel(scheduled: [Date], now: Date, lastProgressAt: Date?) -> Date? {
        guard let lastProgressAt, let next = scheduled.filter({ $0 > now }).min(),
            next.timeIntervalSince(now) <= lead, next.timeIntervalSince(lastProgressAt) < quiet
        else { return nil }
        return next
    }

    /// The times a chain for `alarmTime` may use, as exact steps on absolute time.
    public static func slots(alarmTime: Date) -> [Date] {
        (1...count).map { alarmTime.addingTimeInterval(Double($0) * spacing) }
    }

    /// Every backup alarm that should exist, ordered by time and then alarm id.
    ///
    /// The active chains and then the nearest get the places. Where two chains or another Birdi alarm (`others`)
    /// would ring within `collisionDistance` of each other, one alarm is left, and between two chains it is the
    /// earlier alarm's.
    public static func backups(for sources: [ChainSource], others: [Date], now: Date) -> [Occurrence] {
        func isEarlier(_ a: ChainSource, _ b: ChainSource) -> Bool {
            if a.ref.originalFireDate != b.ref.originalFireDate {
                return a.ref.originalFireDate < b.ref.originalFireDate
            }
            return a.ref.alarmID.uuidString < b.ref.alarmID.uuidString
        }
        func isNear(_ date: Date, _ dates: [Date]) -> Bool {
            dates.contains { abs($0.timeIntervalSince(date)) < collisionDistance }
        }

        let ahead = sources.map { source in
            (
                source: source,
                slots: slots(alarmTime: source.ref.originalFireDate).filter { $0 > now && $0 > source.startAfter }
            )
        }
        let chosen = ahead
            .filter { !$0.slots.isEmpty }
            .sorted {
                if $0.source.isActive != $1.source.isActive { return $0.source.isActive }
                return isEarlier($0.source, $1.source)
            }
            .prefix(maxChains)
            .sorted { isEarlier($0.source, $1.source) }

        // A cancelled slot stays quiet, whichever chain would fill it.
        let cancelled = sources.flatMap(\.cancelled)
        var taken: [Date] = []
        var result: [Occurrence] = []
        for chain in chosen {
            for slot in chain.slots where !isNear(slot, cancelled) && !isNear(slot, others) && !isNear(slot, taken) {
                taken.append(slot)
                result.append(
                    Occurrence(
                        alarmID: chain.source.ref.alarmID, fireDate: slot, kind: .backup,
                        originalFireDate: chain.source.ref.originalFireDate))
            }
        }
        return result.sorted {
            if $0.fireDate != $1.fireDate { return $0.fireDate < $1.fireDate }
            return $0.alarmID.uuidString < $1.alarmID.uuidString
        }
    }
}

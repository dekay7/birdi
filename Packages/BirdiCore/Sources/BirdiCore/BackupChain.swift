import Foundation

// The backup alarms of a Heavy Sleeper occurrence (HS-09, DEC-02). Stub: the rules follow.

public struct ChainSource: Sendable, Equatable {
    public var ref: OccurrenceRef
    public var startAfter: Date
    public var cancelled: [Date]
    public var isActive: Bool

    public init(ref: OccurrenceRef, startAfter: Date, cancelled: [Date], isActive: Bool) {
        self.ref = ref
        self.startAfter = startAfter
        self.cancelled = cancelled
        self.isActive = isActive
    }
}

public enum BackupChain {
    public static func slots(alarmTime: Date) -> [Date] { [] }

    public static func backups(for sources: [ChainSource], others: [Date], now: Date) -> [Occurrence] { [] }
}

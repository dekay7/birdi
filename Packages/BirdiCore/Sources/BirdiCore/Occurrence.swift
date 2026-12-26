import Foundation

public enum OccurrenceKind: String, Sendable, Hashable, Codable {
    case primary
    case wakeUpCheck
    case backup
}

/// Identifies one primary occurrence of an alarm by its original fire date.
public struct OccurrenceRef: Sendable, Hashable, Codable {
    public var alarmID: UUID
    public var originalFireDate: Date

    public init(alarmID: UUID, originalFireDate: Date) {
        self.alarmID = alarmID
        self.originalFireDate = originalFireDate
    }
}

/// Resync identity of a scheduled occurrence. Never the AlarmKit ID.
public struct OccurrenceKey: Sendable, Hashable, Codable {
    public var alarmID: UUID
    public var fireDate: Date
    public var kind: OccurrenceKind

    public init(alarmID: UUID, fireDate: Date, kind: OccurrenceKind) {
        self.alarmID = alarmID
        self.fireDate = fireDate
        self.kind = kind
    }
}

public struct Occurrence: Sendable, Hashable, Codable {
    public var alarmID: UUID
    public var fireDate: Date
    public var kind: OccurrenceKind
    /// For `.primary`, equal to `fireDate`. For `.wakeUpCheck` and `.backup`, the primary's fire date.
    public var originalFireDate: Date

    public init(alarmID: UUID, fireDate: Date, kind: OccurrenceKind, originalFireDate: Date) {
        self.alarmID = alarmID
        self.fireDate = fireDate
        self.kind = kind
        self.originalFireDate = originalFireDate
    }

    public var key: OccurrenceKey {
        OccurrenceKey(alarmID: alarmID, fireDate: fireDate, kind: kind)
    }

    public var ref: OccurrenceRef {
        OccurrenceRef(alarmID: alarmID, originalFireDate: originalFireDate)
    }
}

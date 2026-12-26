import Foundation

/// Value-type snapshot of an alarm, as BirdiCore sees it.
///
/// Weekday numbering everywhere: 1 = Sunday ... 7 = Saturday.
public struct AlarmSpec: Sendable, Hashable, Codable {
    public var id: UUID
    public var hour: Int
    public var minute: Int
    /// 1 = Sunday ... 7 = Saturday. Empty means one-time.
    public var repeatDays: [Int]
    public var isEnabled: Bool
    /// Fire date of the skipped occurrence; cleared once it passes.
    public var skippedOccurrence: Date?
    public var sunriseEnabled: Bool
    public var sunriseDurationMinutes: Int
    public var wakeUpCheckEnabled: Bool
    public var wakeUpCheckDelayMinutes: Int
    public var toneID: String
    public var heavySleeperEnabled: Bool

    public init(
        id: UUID = UUID(),
        hour: Int = 7,
        minute: Int = 0,
        repeatDays: [Int] = [],
        isEnabled: Bool = true,
        skippedOccurrence: Date? = nil,
        sunriseEnabled: Bool = true,
        sunriseDurationMinutes: Int = 20,
        wakeUpCheckEnabled: Bool = false,
        wakeUpCheckDelayMinutes: Int = 5,
        toneID: String = "crisp_chime",
        heavySleeperEnabled: Bool = false
    ) {
        self.id = id
        self.hour = hour
        self.minute = minute
        self.repeatDays = repeatDays
        self.isEnabled = isEnabled
        self.skippedOccurrence = skippedOccurrence
        self.sunriseEnabled = sunriseEnabled
        self.sunriseDurationMinutes = sunriseDurationMinutes
        self.wakeUpCheckEnabled = wakeUpCheckEnabled
        self.wakeUpCheckDelayMinutes = wakeUpCheckDelayMinutes
        self.toneID = toneID
        self.heavySleeperEnabled = heavySleeperEnabled
    }

    /// A one-time alarm has no repeat days.
    public var isOneTime: Bool { repeatDays.isEmpty }
}

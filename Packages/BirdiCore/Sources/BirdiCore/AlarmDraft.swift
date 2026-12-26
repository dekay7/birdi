import Foundation

/// The editable values of one alarm, as the editor sees them (RESEARCH Pattern 5).
///
/// The editor edits a draft and saves `draft.validated()`, so a stored alarm never carries
/// an out-of-range value (T-01-05). Weekday numbering: 1 = Sunday ... 7 = Saturday.
public struct AlarmDraft: Codable, Hashable, Sendable {
    /// Longest label kept, counted in Characters (grapheme clusters).
    public static let maxLabelLength = 60

    private static let defaultToneID = "crisp_chime"
    private static let defaultSunriseDuration = 20
    private static let dayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    public var label: String
    public var hour: Int
    public var minute: Int
    public var repeatDays: [Int]
    public var isEnabled: Bool
    public var sunrise: SunriseConfig
    public var audio: AudioConfig
    public var heavySleeper: HeavySleeperConfig
    public var wakeUpCheckEnabled: Bool
    public var wakeUpCheckDelayMinutes: Int

    public init(
        label: String = "",
        hour: Int = 7,
        minute: Int = 0,
        repeatDays: [Int] = [2, 3, 4, 5, 6],
        isEnabled: Bool = true,
        sunrise: SunriseConfig = SunriseConfig(),
        audio: AudioConfig = AudioConfig(),
        heavySleeper: HeavySleeperConfig = HeavySleeperConfig(),
        wakeUpCheckEnabled: Bool = false,
        wakeUpCheckDelayMinutes: Int = WakeUpCheckTiming.defaultDelay
    ) {
        self.label = label
        self.hour = hour
        self.minute = minute
        self.repeatDays = repeatDays
        self.isEnabled = isEnabled
        self.sunrise = sunrise
        self.audio = audio
        self.heavySleeper = heavySleeper
        self.wakeUpCheckEnabled = wakeUpCheckEnabled
        self.wakeUpCheckDelayMinutes = wakeUpCheckDelayMinutes
    }

    /// D-05: 7:00 AM, Monday to Friday, sunrise on for 20 minutes, tone crisp_chime.
    /// D-08: Wake-Up Check off. D-07: its delay is 5 minutes.
    public static func newAlarm() -> AlarmDraft {
        AlarmDraft()
    }

    /// Returns a copy with every field forced into its valid range. Idempotent.
    public func validated() -> AlarmDraft {
        var copy = self

        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.label = String(trimmed.prefix(AlarmDraft.maxLabelLength))

        copy.hour = min(max(hour, 0), 23)
        copy.minute = min(max(minute, 0), 59)
        copy.repeatDays = Array(Set(repeatDays.filter { (1...7).contains($0) })).sorted()

        if !SunriseConfig.durationOptions.contains(sunrise.durationMinutes) {
            copy.sunrise.durationMinutes = AlarmDraft.defaultSunriseDuration
        }

        // Clamp first, then snap to the nearest 0.05. A NaN volume becomes silent rather than propagating.
        let rawVolume = audio.preAlarmMaxVolume.isNaN ? 0 : audio.preAlarmMaxVolume
        let clamped = min(max(rawVolume, 0), 1)
        copy.audio.preAlarmMaxVolume = (clamped * 20).rounded() / 20
        if audio.primaryAlarmSoundID.isEmpty {
            copy.audio.primaryAlarmSoundID = AlarmDraft.defaultToneID
        }
        // nil means "no pre-alarm sound" and stays. Any other id must be a shipped loop; an alarm saved with a
        // loop that left the library later gets the default instead of a picker with nothing selected.
        if let loopID = audio.preAlarmSoundID, !PreAlarmLoop.ids.contains(loopID) {
            copy.audio.preAlarmSoundID = AudioConfig().preAlarmSoundID
        }

        copy.wakeUpCheckDelayMinutes = WakeUpCheckTiming.normalizedDelay(wakeUpCheckDelayMinutes)
        copy.heavySleeper = heavySleeper.normalized()
        return copy
    }

    /// Maps the draft into the value the scheduler consumes.
    public func spec(id: UUID, skippedOccurrence: Date?) -> AlarmSpec {
        AlarmSpec(
            id: id,
            hour: hour,
            minute: minute,
            repeatDays: repeatDays,
            isEnabled: isEnabled,
            skippedOccurrence: skippedOccurrence,
            sunriseEnabled: sunrise.isEnabled,
            sunriseDurationMinutes: sunrise.durationMinutes,
            wakeUpCheckEnabled: wakeUpCheckEnabled,
            wakeUpCheckDelayMinutes: wakeUpCheckDelayMinutes,
            toneID: audio.primaryAlarmSoundID,
            heavySleeperEnabled: heavySleeper.isEnabled
        )
    }

    /// "Once", "Every day", "Weekdays", "Weekends", or short day names in Sunday-first order.
    public static func repeatSummary(_ days: [Int]) -> String {
        let valid = Array(Set(days.filter { (1...7).contains($0) })).sorted()
        switch valid {
        case []: return "Once"
        case [1, 2, 3, 4, 5, 6, 7]: return "Every day"
        case [2, 3, 4, 5, 6]: return "Weekdays"
        case [1, 7]: return "Weekends"
        default: return valid.map { dayNames[$0 - 1] }.joined(separator: ", ")
        }
    }

    /// The label to show in lists: "Alarm" when the label is empty or only whitespace.
    public static func displayLabel(_ label: String) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Alarm" : label
    }
}

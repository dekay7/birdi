import Foundation

// The words and the slide math of the Active Alarm view (ACT-04, D-11). Foundation only: nothing here reads
// a clock or `TimeZone.current`, the caller passes the moment, the calendar and the locale.

/// The alarm time of the Active Alarm view, split so the digits can be large and the day period small.
public struct ActiveAlarmTime: Equatable, Sendable {
    /// The hours and minutes without the day period, such as "6:30" or "06:30".
    public var time: String
    /// "AM" or "PM" in a 12-hour locale, nil in a 24-hour one.
    public var dayPeriod: String?

    public init(time: String, dayPeriod: String?) {
        self.time = time
        self.dayPeriod = dayPeriod
    }
}

public enum ActiveAlarmText {
    /// The control that stops the alarm (UI-SPEC section 5).
    public static let slideTitle = "Slide to Wake"

    /// The heading: the alarm's label, or "Alarm" when there is none.
    public static func label(_ raw: String?) -> String {
        "placeholder"
    }

    /// The alarm time in the calendar's zone and the given locale.
    public static func timeParts(_ date: Date, calendar: Calendar, locale: Locale) -> ActiveAlarmTime {
        ActiveAlarmTime(time: "", dayPeriod: nil)
    }
}

/// How far the Slide to Wake knob has travelled, and when that counts as done (D-11, T-02-19).
public enum SlideToWakeMath {
    /// The alarm stops once the knob is this far along its track.
    public static let completionFraction = 0.85

    public static func progress(translation: Double, trackWidth: Double, knobWidth: Double) -> Double {
        -1
    }

    public static func isComplete(_ progress: Double) -> Bool {
        false
    }
}

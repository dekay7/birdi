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
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "Alarm" : trimmed
    }

    /// The alarm time in the calendar's zone and the given locale.
    ///
    /// The pattern is the locale's own short time pattern, the one `BedsideText` shows, so the digits here
    /// match the peek line. When that pattern has a day period, the digits are formatted with the period
    /// taken out and the period is formatted on its own.
    public static func timeParts(_ date: Date, calendar: Calendar, locale: Locale) -> ActiveAlarmTime {
        let full = DateFormatter()
        full.locale = locale
        full.timeZone = calendar.timeZone
        full.dateStyle = .none
        full.timeStyle = .short
        let pattern = full.dateFormat ?? ""

        // A letter "a" outside quotes is the day period. Quoted text is literal.
        var inQuote = false
        var hasPeriod = false
        var withoutPeriod = ""
        for character in pattern {
            if character == "'" {
                inQuote.toggle()
                withoutPeriod.append(character)
            } else if character == "a", !inQuote {
                hasPeriod = true
            } else {
                withoutPeriod.append(character)
            }
        }
        guard hasPeriod else {
            return ActiveAlarmTime(time: full.string(from: date), dayPeriod: nil)
        }

        // Spaces left where the period was, including the narrow no-break space newer systems put there.
        let spaces = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{202F}\u{00A0}"))
        let digits = DateFormatter()
        digits.locale = locale
        digits.timeZone = calendar.timeZone
        digits.dateFormat = withoutPeriod.trimmingCharacters(in: spaces)

        let period = DateFormatter()
        period.locale = locale
        period.timeZone = calendar.timeZone
        period.dateFormat = "a"
        return ActiveAlarmTime(time: digits.string(from: date), dayPeriod: period.string(from: date))
    }
}

/// How far the Slide to Wake knob has travelled, and when that counts as done (D-11, T-02-19).
public enum SlideToWakeMath {
    /// The alarm stops once the knob is this far along its track.
    public static let completionFraction = 0.85

    /// The share of the knob's travel that a drag of `translation` covers, from 0 to 1. The knob travels the
    /// track width minus its own width (pass the knob's width plus its insets). A track with no room to
    /// travel, or a distance that is not a number, reads as 0, so it can never complete by accident.
    public static func progress(translation: Double, trackWidth: Double, knobWidth: Double) -> Double {
        let travel = trackWidth - knobWidth
        guard travel > 0, translation.isFinite else { return 0 }
        return min(max(translation / travel, 0), 1)
    }

    /// True once the knob is far enough along to stop the alarm. Anything short of it springs back.
    public static func isComplete(_ progress: Double) -> Bool {
        progress >= completionFraction
    }
}

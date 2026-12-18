import Foundation

/// The text a ringing alarm shows on the Lock Screen, Dynamic Island and StandBy (WGT-01).
///
/// The widget extension builds every line through here so the rules (fallback title, trimming,
/// which lines are present and in what order) are tested on Linux instead of only in a UI target.
/// Copy is plain and friendly, with no em dashes.
public enum AlarmDisplay {
    /// Shown when the label is empty or only whitespace.
    public static let defaultTitle = "Alarm"

    /// How many Characters the compact Dynamic Island trailing slot shows.
    public static let compactTitleLength = 8

    /// The label trimmed of surrounding whitespace and newlines, or `defaultTitle` when nothing is left.
    public static func title(label: String) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? defaultTitle : trimmed
    }

    /// The title cut to `compactTitleLength` Characters. It counts Characters, not scalars or UTF-16 units,
    /// so an emoji or a combined glyph is never split in half.
    public static func compactTitle(label: String) -> String {
        String(title(label: label).prefix(compactTitleLength))
    }

    /// "Sunrise from 6:40 AM", with the time written in the calendar's time zone and the given locale.
    /// Nil when the alarm has no sunrise.
    public static func sunriseLine(sunriseTime: Date?, calendar: Calendar, locale: Locale) -> String? {
        guard let sunriseTime else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return "Sunrise from \(formatter.string(from: sunriseTime))"
    }

    /// "Wake-up challenge on" when the alarm has a challenge, otherwise nil.
    public static func challengeLine(hasChallenge: Bool) -> String? {
        hasChallenge ? "Wake-up challenge on" : nil
    }

    /// Title first, then the sunrise line, then the challenge line. Absent lines are left out and the
    /// order never changes.
    public static func lines(
        label: String,
        sunriseTime: Date?,
        hasChallenge: Bool,
        calendar: Calendar,
        locale: Locale
    ) -> [String] {
        var result = [title(label: label)]
        if let sunrise = sunriseLine(sunriseTime: sunriseTime, calendar: calendar, locale: locale) {
            result.append(sunrise)
        }
        if let challenge = challengeLine(hasChallenge: hasChallenge) {
            result.append(challenge)
        }
        return result
    }
}

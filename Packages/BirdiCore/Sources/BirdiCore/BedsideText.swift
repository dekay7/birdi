import Foundation

// The words of Bedside Mode that tests and several screens share (BED-01). Plain English, no em dashes.
// This file reads no clock and no `TimeZone.current`: the caller passes the moment.

public enum BedsideText {
    /// The button on the Next Alarm card that starts Bedside Mode.
    public static let startButtonTitle = "Start Bedside Mode"
    /// The accessibility hint of that button.
    public static let startButtonHint = "Dims the screen and keeps it on until your alarm."
    /// The line under the button when the device will not ring, so Bedside Mode is not offered.
    public static let ringOffHint = "Turn on Ring Alarms on This Device to use Bedside Mode."
    /// The VoiceOver action that leaves Bedside Mode.
    public static let exitActionName = "Exit Bedside Mode"

    /// The second peek line, under the alarm time.
    public static let exitHint = "Swipe up to exit"
    /// The label of the I'm Up button on the Bedside screen, the same words as on the Next Alarm card.
    public static let imUpTitle = "I'm Up (Turn Off Alarm)"
    /// The VoiceOver action that reveals the I'm Up button while its window is open.
    public static let showImUpActionName = "Show I'm Up"

    /// The first peek line: "Alarm at 6:30 AM". The time is the real alarm time in the calendar's zone and
    /// the given locale, with AM or PM.
    public static func alarmAt(_ fireDate: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return "Alarm at \(formatter.string(from: fireDate))"
    }

    /// What VoiceOver reads for the clock: "Bedside clock, 2:15 AM". The time is shown in the calendar's
    /// zone and the given locale.
    public static func clockAccessibilityLabel(time: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return "Bedside clock, \(formatter.string(from: time))"
    }
}

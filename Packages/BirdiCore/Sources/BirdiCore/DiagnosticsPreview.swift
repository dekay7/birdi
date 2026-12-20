import Foundation

// Previews and tests in Settings, Diagnostics (CHK-02, SCHED-03, SCHED-04, SCHED-07). The person can see the
// prompts and notifications Birdi shows without setting real alarms. Everything here is pure: the sentinel
// alarm ID that marks a preview, the request ids, every preview sentence, the sample data and the report
// words, so they are tested on Linux. This file reads no clock and no `TimeZone.current`: the caller passes
// the moment, the calendar and the locale.

/// The fixed values and words behind the previews.
public enum DiagnosticsPreview {
    /// The alarm ID every preview notification carries in its payload. The app routes a response whose payload
    /// holds this ID to the preview screen, before any real branch. A stored alarm gets a random UUID, which
    /// can never equal this fixed value, and the real confirm path already ignores an alarm that is not stored
    /// (threat T-01-26), so a mistake in the routing would still change nothing.
    public static let alarmID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0xB1, 0x4D, 0xB1, 0x4D, 0xB1, 0x4D, 0xB1, 0x4D))

    /// The id of the test "Are you up?" notification request. It must not start with the real check prefix
    /// (the one that begins every Wake-Up Check id): the coordinator removes every pending notification with it
    /// that no stored entry backs, so the next resync would delete a preview that used it.
    public static let wakeUpCheckNotificationID = "birdi.preview.wakeupcheck"

    /// The id of the test "Time zone changed" notification request.
    public static let timeZoneNotificationID = "birdi.preview.timezone"

    /// How long the test "Are you up?" notification waits, so the person can leave Birdi or lock the phone.
    public static let notificationDelaySeconds = 5

    /// The test notification keeps the real title, so it looks the same.
    public static let notificationTitle = "Are you up?"

    /// The test notification's body says it is a test.
    public static let notificationBody = "This is a test from Previews and tests in Settings. Nothing will change."
}

/// What the person last did with a preview, in words. Stored by name, so it is a String raw-value enum.
public enum PreviewResult: String, Sendable, Equatable, CaseIterable {
    case promptImUp
    case promptNotYet
    case notificationImUp
    case notificationNotYet
    case notificationOpened

    public var line: String {
        switch self {
        case .promptImUp:
            "You pressed \(WakeUpPromptText.confirmTitle). This was a preview, nothing changed."
        case .promptNotYet:
            "You pressed \(WakeUpPromptText.declineTitle). This was a preview, nothing changed."
        case .notificationImUp:
            "You tapped \(WakeUpPromptText.confirmTitle) on the preview notification. Nothing changed."
        case .notificationNotYet:
            "You tapped \(WakeUpPromptText.declineTitle) on the preview notification. Nothing changed."
        case .notificationOpened:
            "You tapped the preview notification. Nothing changed. A real one opens the Are you up prompt."
        }
    }

    /// "At 7:02 AM. " and then the line, with the time in the calendar's zone and the given locale.
    public func stampedLine(at date: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return "At \(formatter.string(from: date)). \(line)"
    }
}

/// What happened when a preview notification was sent, in words.
public enum PreviewSendOutcome: Sendable, Equatable {
    case sentAfter(seconds: Int)
    case sentNow
    case notificationsOff
    case notificationsNotAllowedYet
    case failed(String)

    public var text: String {
        switch self {
        case .sentAfter(let seconds):
            "Sent. It arrives in \(seconds) seconds. Leave Birdi or lock the phone, then press and hold the notification, or pull it down, to see \(WakeUpPromptText.confirmTitle) and \(WakeUpPromptText.declineTitle)."
        case .sentNow:
            "Sent. It should appear now."
        case .notificationsOff:
            "Notifications are off for Birdi, so nothing was sent. Turn them on in iOS Settings and try again."
        case .notificationsNotAllowedYet:
            "Birdi has not been allowed to send notifications yet, so nothing was sent. Birdi asks when you turn on a Wake-Up Check, or you can allow notifications in iOS Settings."
        case .failed(let reason):
            "Nothing was sent: \(reason)"
        }
    }
}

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

    /// Shown above every sample banner, so a sample is never taken for a real message.
    public static let sampleCaption = "Sample only. This is not a real message."

    /// Shown above the full-screen prompt preview.
    public static let promptPreviewBanner = "Preview only. Nothing you press here changes anything."

    // MARK: Sample data

    /// The words of the full-screen "Are you up?" prompt for a sample alarm that rang at 7:00 and has its
    /// follow-up at 7:06 on the calendar's day of `now`. It uses the real prompt's own code, so the preview
    /// words cannot drift from the real ones.
    public static func samplePrompt(now: Date, calendar: Calendar, locale: Locale) -> WakeUpPromptText {
        let day = calendar.dateComponents([.year, .month, .day], from: now)
        func at(minute: Int) -> Date {
            var parts = day
            parts.hour = 7
            parts.minute = minute
            return calendar.date(from: parts) ?? now
        }
        return WakeUpPromptText.make(
            label: "Sample alarm",
            ring: at(minute: 0),
            followUp: at(minute: 6),
            calendar: calendar,
            locale: locale
        )
    }

    /// A time zone notice from New York to Berlin with one sample alarm that moved to another day, built from
    /// `now` so its new ring is still ahead. It is only ever shown, never stored.
    public static func sampleTimeZoneNotice(now: Date, calendar: Calendar) -> TimeZoneChangeNotice {
        let day = calendar.dateComponents([.year, .month, .day], from: now)
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        var berlin = Calendar(identifier: .gregorian)
        berlin.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .gmt

        func ring(in zoneCalendar: Calendar, daysAhead: Int) -> Date {
            var parts = day
            parts.hour = 7
            parts.minute = 0
            let base = zoneCalendar.date(from: parts) ?? now
            return zoneCalendar.date(byAdding: .day, value: daysAhead, to: base) ?? base
        }

        let change = TimeZoneRingChange(
            alarmID: alarmID,
            label: "Sample alarm",
            oldRing: ring(in: newYork, daysAhead: 1),
            newRing: ring(in: berlin, daysAhead: 2)
        )
        return TimeZoneChangeNotice(
            detectedAt: now,
            oldZoneIdentifier: "America/New_York",
            newZoneIdentifier: "Europe/Berlin",
            changes: [change]
        )
    }

    /// The title and body of the test "Time zone changed" notification: the real words, with "This is a test."
    /// in front of the body.
    public static func timeZoneNotificationText(
        now: Date,
        calendar: Calendar,
        locale: Locale
    ) -> PreviewNotificationText {
        let notice = sampleTimeZoneNotice(now: now, calendar: calendar)
        return PreviewNotificationText(
            title: notice.notificationTitle,
            body: "This is a test. " + notice.notificationBody(locale: locale)
        )
    }

    /// Every message Home can show about the schedule, most serious first, so one control can step through
    /// them all.
    public static let sampleScheduleStatuses: [ScheduleStatus] = [
        .paused(.storageUnavailable),
        .paused(.fetchFailed),
        .paused(.alarmKitReadFailed),
        .denied,
        .ringOff,
        .limitReached,
        .schedulingError,
    ]
}

/// The title and body of a notification Birdi sends as a test.
public struct PreviewNotificationText: Sendable, Equatable {
    public var title: String
    public var body: String

    public init(title: String, body: String) {
        self.title = title
        self.body = body
    }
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

// MARK: Background refresh report (SCHED-03, SCHED-04)

/// What iOS says about Background App Refresh for Birdi.
public enum BackgroundRefreshAvailability: Sendable, Equatable, CaseIterable {
    case available
    case denied
    case restricted
    case unknown

    public var words: String {
        switch self {
        case .available:
            "On for Birdi."
        case .denied:
            "Off for Birdi. Turn on Background App Refresh for Birdi in iOS Settings, under General, then Background App Refresh."
        case .restricted:
            "Restricted by iOS, for example by parental controls or a device profile. Birdi cannot change this."
        case .unknown:
            "Not known. iOS gave an answer Birdi does not recognize."
        }
    }
}

/// The last thing that made Birdi re-check its alarms: the trigger in plain words, and when.
public struct ResyncStamp: Sendable, Equatable {
    public var words: String
    public var time: Date

    public init(words: String, time: Date) {
        self.words = words
        self.time = time
    }
}

/// What iOS answered when Birdi last asked it to run a background refresh.
public enum RefreshRequestOutcome: Sendable, Equatable {
    case accepted
    /// iOS refused the request. The text is short plain words, already cleaned by `cleanError`.
    case refused(String)
}

/// The last time Birdi asked iOS to run a background refresh: when it asked, the earliest time it asked for,
/// and whether iOS accepted. It says nothing about whether iOS ever ran the refresh.
public struct RefreshRequestStamp: Sendable, Equatable {
    public var askedAt: Date
    public var earliestStart: Date?
    public var outcome: RefreshRequestOutcome

    public init(askedAt: Date, earliestStart: Date?, outcome: RefreshRequestOutcome) {
        self.askedAt = askedAt
        self.earliestStart = earliestStart
        self.outcome = outcome
    }

    /// The longest error text shown or stored.
    public static let maxErrorLength = 120

    /// Makes an error text short and plain: line breaks and runs of spaces become one space, an em dash
    /// becomes a hyphen, the text is cut at `maxErrorLength`, and an empty text reads "unknown error".
    public static func cleanError(_ text: String) -> String {
        let spaced = text.replacingOccurrences(of: "\u{2014}", with: "-")
        let words = spaced.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        guard !words.isEmpty else { return "unknown error" }
        return String(words.prefix(maxErrorLength))
    }
}

/// One line of a diagnostics block: a label and its value.
public struct DiagnosticsRow: Sendable, Equatable {
    public var label: String
    public var value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}

/// The Background refresh block of Previews and tests: six rows and one sentence about what Birdi cannot
/// force. It reports and never changes anything.
public struct BackgroundRefreshReport: Sendable, Equatable {
    public var rows: [DiagnosticsRow]
    public var explanation: String

    public static let explanationText =
        "iOS decides when background refreshes run, and nothing wakes Birdi when the time zone changes, so Birdi notices a change the next time it runs."

    /// A missing time reads "never". Times show the month and day and the short time, joined by " at ", in the
    /// calendar's zone and the given locale.
    public static func make(
        availability: BackgroundRefreshAvailability,
        lastRequest: RefreshRequestStamp?,
        lastBackgroundRefresh: Date?,
        lastTimeZoneEvent: Date?,
        lastResync: ResyncStamp?,
        calendar: Calendar,
        locale: Locale
    ) -> BackgroundRefreshReport {
        func text(_ date: Date?) -> String {
            guard let date else { return "never" }
            return timeText(date, calendar: calendar, locale: locale)
        }
        let resyncText: String
        if let lastResync {
            resyncText = "\(timeText(lastResync.time, calendar: calendar, locale: locale)), started by \(lastResync.words)"
        } else {
            resyncText = "never"
        }
        let requestText: String
        let resultText: String
        if let lastRequest {
            var asked = timeText(lastRequest.askedAt, calendar: calendar, locale: locale)
            if let earliest = lastRequest.earliestStart {
                asked += ", earliest start \(timeText(earliest, calendar: calendar, locale: locale))"
            }
            requestText = asked
            switch lastRequest.outcome {
            case .accepted:
                resultText = "accepted"
            case .refused(let reason):
                resultText = "refused: \(RefreshRequestStamp.cleanError(reason))"
            }
        } else {
            requestText = "never"
            resultText = "never"
        }
        return BackgroundRefreshReport(
            rows: [
                DiagnosticsRow(label: "Background App Refresh", value: availability.words),
                DiagnosticsRow(label: "Last asked iOS to run a refresh", value: requestText),
                DiagnosticsRow(label: "iOS's answer to that request", value: resultText),
                DiagnosticsRow(label: "Birdi's refresh last ran", value: text(lastBackgroundRefresh)),
                DiagnosticsRow(label: "iOS last told Birdi the time zone changed", value: text(lastTimeZoneEvent)),
                DiagnosticsRow(label: "Birdi last re-checked its alarms", value: resyncText),
            ],
            explanation: explanationText
        )
    }

    /// "Dec 20 at 3:12 AM". The day comes from a month and day template and the time from the short time
    /// style, so the text does not depend on the date-time pattern ICU picks for the locale.
    private static func timeText(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        let day = DateFormatter()
        day.locale = locale
        day.timeZone = calendar.timeZone
        day.dateFormat = DateFormatter.dateFormat(fromTemplate: "MMMd", options: 0, locale: locale)
        let time = DateFormatter()
        time.locale = locale
        time.timeZone = calendar.timeZone
        time.dateStyle = .none
        time.timeStyle = .short
        return "\(day.string(from: date)) at \(time.string(from: date))"
    }
}

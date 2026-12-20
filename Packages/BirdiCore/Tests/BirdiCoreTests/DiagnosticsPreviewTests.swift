import Foundation
import Testing
@testable import BirdiCore

// Fixed zones and en_US throughout. Nothing here reads Date() or TimeZone.current.

@Suite("Diagnostics previews (CHK-02, SCHED-03, SCHED-04, SCHED-07)")
struct DiagnosticsPreviewTests {
    private let ny = makeCalendar("America/New_York")
    private let kolkata = makeCalendar("Asia/Kolkata")
    private let enUS = Locale(identifier: "en_US")
    private let emDash = "\u{2014}"

    /// Newer ICU data separates the time from AM or PM with a narrow no-break space. Fold every such
    /// space to a plain one so the same expectation holds on Linux and on Apple platforms.
    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    private let allResults: [PreviewResult] = [
        .promptImUp, .promptNotYet, .notificationImUp, .notificationNotYet, .notificationOpened,
    ]

    private var allOutcomes: [PreviewSendOutcome] {
        [.sentAfter(seconds: 5), .sentNow, .notificationsOff, .notificationsNotAllowedYet, .failed("boom")]
    }

    // MARK: The sentinel and the preview ids

    @Test("The sentinel alarm ID is fixed, starts with an all-zero prefix and is not a random UUID")
    func sentinelIsFixed() {
        #expect(DiagnosticsPreview.alarmID == DiagnosticsPreview.alarmID)
        #expect(DiagnosticsPreview.alarmID.uuidString.hasPrefix("00000000-0000-0000"))
        #expect(UUID() != DiagnosticsPreview.alarmID)
    }

    @Test("The preview request ids are fixed, differ, and never use the real check prefix")
    func previewIds() {
        #expect(DiagnosticsPreview.wakeUpCheckNotificationID == "birdi.preview.wakeupcheck")
        #expect(DiagnosticsPreview.timeZoneNotificationID == "birdi.preview.timezone")
        #expect(!DiagnosticsPreview.wakeUpCheckNotificationID.hasPrefix("wakeupcheck."))
        #expect(!DiagnosticsPreview.timeZoneNotificationID.hasPrefix("wakeupcheck."))
        #expect(DiagnosticsPreview.wakeUpCheckNotificationID != DiagnosticsPreview.timeZoneNotificationID)
    }

    @Test("The test notification arrives in 5 seconds and says it is a test")
    func notificationWords() {
        #expect(DiagnosticsPreview.notificationDelaySeconds == 5)
        #expect(DiagnosticsPreview.notificationTitle == "Are you up?")
        #expect(
            DiagnosticsPreview.notificationBody
                == "This is a test from Previews and tests in Settings. Nothing will change."
        )
        #expect(DiagnosticsPreview.notificationBody.contains("test"))
    }

    // MARK: PreviewResult

    @Test("The five preview results have their exact lines, built from the prompt's button words")
    func resultLines() {
        #expect(PreviewResult.promptImUp.line == "You pressed I'm up. This was a preview, nothing changed.")
        #expect(PreviewResult.promptNotYet.line == "You pressed Not yet. This was a preview, nothing changed.")
        #expect(
            PreviewResult.notificationImUp.line == "You tapped I'm up on the preview notification. Nothing changed."
        )
        #expect(
            PreviewResult.notificationNotYet.line
                == "You tapped Not yet on the preview notification. Nothing changed."
        )
        #expect(
            PreviewResult.notificationOpened.line
                == "You tapped the preview notification. Nothing changed. A real one opens the Are you up prompt."
        )
        #expect(PreviewResult.promptImUp.line.contains(WakeUpPromptText.confirmTitle))
        #expect(PreviewResult.promptNotYet.line.contains(WakeUpPromptText.declineTitle))
    }

    @Test("The preview results are distinct, non-empty and have no em dash")
    func resultsDistinct() {
        let lines = allResults.map(\.line)
        #expect(Set(lines).count == lines.count)
        for line in lines {
            #expect(!line.isEmpty)
            #expect(!line.contains(emDash))
        }
    }

    @Test("A preview result round-trips through its stored name and an unknown name is nil")
    func resultRoundTrip() {
        for result in allResults {
            #expect(PreviewResult(rawValue: result.rawValue) == result)
        }
        #expect(PreviewResult(rawValue: "somethingElse") == nil)
    }

    @Test("A stamped line leads with the time in the calendar's zone")
    func stampedLine() {
        let date = makeDate(ny, 2026, 12, 20, 7, 2)
        let line = PreviewResult.notificationImUp.stampedLine(at: date, calendar: ny, locale: enUS)
        #expect(plain(line) == "At 7:02 AM. " + PreviewResult.notificationImUp.line)

        let other = PreviewResult.notificationImUp.stampedLine(at: date, calendar: kolkata, locale: enUS)
        #expect(plain(other) != plain(line))
        #expect(plain(other).hasPrefix("At 5:32 PM. "))
    }

    // MARK: PreviewSendOutcome

    @Test("The send outcomes have their exact words")
    func outcomeWords() {
        #expect(
            PreviewSendOutcome.sentAfter(seconds: 5).text
                == "Sent. It arrives in 5 seconds. Leave Birdi or lock the phone, then press and hold the notification, or pull it down, to see I'm up and Not yet."
        )
        #expect(PreviewSendOutcome.sentNow.text == "Sent. It should appear now.")
        #expect(
            PreviewSendOutcome.notificationsOff.text
                == "Notifications are off for Birdi, so nothing was sent. Turn them on in iOS Settings and try again."
        )
        #expect(
            PreviewSendOutcome.notificationsNotAllowedYet.text
                == "Birdi has not been allowed to send notifications yet, so nothing was sent. Birdi asks when you turn on a Wake-Up Check, or you can allow notifications in iOS Settings."
        )
        #expect(PreviewSendOutcome.failed("boom").text == "Nothing was sent: boom")
    }

    @Test("The send outcomes are distinct and have no em dash")
    func outcomesDistinct() {
        let texts = allOutcomes.map(\.text)
        #expect(Set(texts).count == texts.count)
        for text in texts {
            #expect(!text.contains(emDash))
        }
    }

    // MARK: Sample prompt, notice, notification and statuses

    @Test("The sample prompt reads like the real one, in the locale's clock style")
    func samplePromptWords() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let prompt = DiagnosticsPreview.samplePrompt(now: now, calendar: ny, locale: enUS)
        #expect(prompt.title == "Are you up?")
        #expect(plain(prompt.detail) == "Sample alarm rang at 7:00 AM.")
        #expect(
            plain(prompt.followUpLine)
                == "A follow-up alarm rings at 7:06 AM unless you tell Birdi you are up."
        )

        let british = DiagnosticsPreview.samplePrompt(now: now, calendar: ny, locale: Locale(identifier: "en_GB"))
        #expect(plain(british.detail) == "Sample alarm rang at 07:00.")
        #expect(plain(british.followUpLine).contains("07:06"))
    }

    @Test("The sample time zone notice moves one alarm to another day and expires at its new ring")
    func sampleNotice() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let notice = DiagnosticsPreview.sampleTimeZoneNotice(now: now, calendar: ny)
        #expect(notice.headline(locale: enUS) == "Your time zone changed to Berlin.")
        #expect(notice.lines(locale: enUS).count == 1)
        #expect(notice.changes.first?.label == "Sample alarm")
        #expect(notice.changes.first?.alarmID == DiagnosticsPreview.alarmID)
        #expect(notice.oldZoneIdentifier == "America/New_York")
        #expect(notice.newZoneIdentifier == "Europe/Berlin")

        let change = notice.changes[0]
        #expect(change.newRing > now)
        #expect(notice.active(at: now) != nil)
        #expect(notice.active(at: change.newRing) == nil)

        let oldDay = makeCalendar("America/New_York").dateComponents([.year, .month, .day], from: change.oldRing)
        let newDay = makeCalendar("Europe/Berlin").dateComponents([.year, .month, .day], from: change.newRing)
        #expect(oldDay != newDay)
        #expect(plain(notice.lines(locale: enUS)[0]).contains("It now rings"))
    }

    @Test("The test Time zone changed notification says it is a test before the real words")
    func timeZoneNotificationWords() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let text = DiagnosticsPreview.timeZoneNotificationText(now: now, calendar: ny, locale: enUS)
        let notice = DiagnosticsPreview.sampleTimeZoneNotice(now: now, calendar: ny)
        #expect(text.title == "Time zone changed")
        #expect(text.body == "This is a test. " + notice.notificationBody(locale: enUS))
        #expect(!text.body.contains(emDash))
    }

    @Test("The seven sample scheduling statuses come in order, with the storage message first")
    func sampleStatuses() {
        let statuses = DiagnosticsPreview.sampleScheduleStatuses
        #expect(
            statuses == [
                .paused(.storageUnavailable), .paused(.fetchFailed), .paused(.alarmKitReadFailed),
                .denied, .ringOff, .limitReached, .schedulingError,
            ]
        )
        #expect(
            statuses[0].message
                == "Alarm scheduling is paused. Birdi could not open your saved alarms. Nothing was deleted, and alarms Birdi already scheduled still ring. Anything you add or change now will not ring and will be lost when you close Birdi. Close and reopen Birdi to try again."
        )
        #expect(Set(statuses.map(\.message)).count == 7)
    }

    @Test("The sample markers say what they are and have no em dash")
    func sampleMarkers() {
        #expect(DiagnosticsPreview.sampleCaption == "Sample only. This is not a real message.")
        #expect(DiagnosticsPreview.promptPreviewBanner == "Preview only. Nothing you press here changes anything.")
        #expect(!DiagnosticsPreview.sampleCaption.contains(emDash))
        #expect(!DiagnosticsPreview.promptPreviewBanner.contains(emDash))
    }

    @Test("Every sample word is free of em dashes")
    func sampleWordsHaveNoEmDash() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let prompt = DiagnosticsPreview.samplePrompt(now: now, calendar: ny, locale: enUS)
        let notice = DiagnosticsPreview.sampleTimeZoneNotice(now: now, calendar: ny)
        var words = [prompt.title, prompt.detail, prompt.followUpLine, notice.headline(locale: enUS)]
        words += notice.lines(locale: enUS)
        words += DiagnosticsPreview.sampleScheduleStatuses.map(\.message)
        for word in words {
            #expect(!word.contains(emDash))
        }
    }

    @Test("The preview source never names the real check prefix")
    func sourceDoesNotNameThePrefix() {
        // The ids are plain strings; this guards the idea (the shell guard guards the file).
        #expect(!DiagnosticsPreview.wakeUpCheckNotificationID.hasPrefix("wakeupcheck."))
        #expect(!DiagnosticsPreview.timeZoneNotificationID.hasPrefix("wakeupcheck."))
    }

    // MARK: Background refresh report (SCHED-04)

    private let enGB = Locale(identifier: "en_GB")

    @Test("The Background App Refresh answer is put in plain words")
    func availabilityWords() {
        #expect(BackgroundRefreshAvailability.available.words == "On for Birdi.")
        #expect(
            BackgroundRefreshAvailability.denied.words
                == "Off for Birdi. Turn on Background App Refresh for Birdi in iOS Settings, under General, then Background App Refresh."
        )
        #expect(
            BackgroundRefreshAvailability.restricted.words
                == "Restricted by iOS, for example by parental controls or a device profile. Birdi cannot change this."
        )
        #expect(
            BackgroundRefreshAvailability.unknown.words == "Not known. iOS gave an answer Birdi does not recognize."
        )
    }

    @Test("The report has six labelled rows in order, with the day and the time joined by at")
    func reportRows() {
        let ran = makeDate(ny, 2026, 12, 20, 3, 12)
        let later = makeDate(ny, 2026, 12, 20, 15, 12)
        let report = BackgroundRefreshReport.make(
            availability: .available,
            lastRequest: RefreshRequestStamp(askedAt: ran, earliestStart: later, outcome: .accepted),
            lastBackgroundRefresh: ran,
            lastTimeZoneEvent: ran,
            lastResync: ResyncStamp(words: "Birdi coming to the front", time: ran),
            calendar: ny,
            locale: enUS
        )
        #expect(
            report.rows.map(\.label)
                == [
                    "Background App Refresh",
                    "Last asked iOS to run a refresh",
                    "iOS's answer to that request",
                    "Birdi's refresh last ran",
                    "iOS last told Birdi the time zone changed",
                    "Birdi last re-checked its alarms",
                ]
        )
        #expect(report.rows[0].value == "On for Birdi.")
        #expect(plain(report.rows[1].value) == "Dec 20 at 3:12 AM, earliest start Dec 20 at 3:12 PM")
        #expect(report.rows[2].value == "accepted")
        #expect(plain(report.rows[3].value) == "Dec 20 at 3:12 AM")
        #expect(plain(report.rows[4].value) == "Dec 20 at 3:12 AM")
        #expect(plain(report.rows[5].value) == "Dec 20 at 3:12 AM, started by Birdi coming to the front")
    }

    @Test("With nothing recorded, rows two to six read never")
    func reportNever() {
        let report = BackgroundRefreshReport.make(
            availability: .denied,
            lastRequest: nil,
            lastBackgroundRefresh: nil,
            lastTimeZoneEvent: nil,
            lastResync: nil,
            calendar: ny,
            locale: enUS
        )
        #expect(report.rows.count == 6)
        #expect(report.rows[0].value == BackgroundRefreshAvailability.denied.words)
        #expect(report.rows[1...5].map(\.value) == ["never", "never", "never", "never", "never"])
    }

    @Test("The clock text follows the calendar's zone and the locale")
    func reportZoneAndLocale() {
        let ran = makeDate(ny, 2026, 12, 20, 3, 12)
        func value(_ calendar: Calendar, _ locale: Locale) -> String {
            let report = BackgroundRefreshReport.make(
                availability: .available,
                lastRequest: nil,
            lastBackgroundRefresh: ran,
                lastTimeZoneEvent: nil,
                lastResync: nil,
                calendar: calendar,
                locale: locale
            )
            return plain(report.rows[3].value)
        }
        #expect(value(kolkata, enUS) != value(ny, enUS))
        #expect(value(kolkata, enUS).contains("1:42 PM"))
        #expect(value(ny, enGB).contains("03:12"))
    }

    @Test("A refused request shows the plain error text, and a request with no earliest time shows only when it was asked")
    func reportRefusedRequest() {
        let asked = makeDate(ny, 2026, 12, 20, 3, 12)
        let refused = BackgroundRefreshReport.make(
            availability: .available,
            lastRequest: RefreshRequestStamp(
                askedAt: asked, earliestStart: nil, outcome: .refused("iOS did not permit this request.")),
            lastBackgroundRefresh: nil,
            lastTimeZoneEvent: nil,
            lastResync: nil,
            calendar: ny,
            locale: enUS
        )
        #expect(plain(refused.rows[1].value) == "Dec 20 at 3:12 AM")
        #expect(refused.rows[2].value == "refused: iOS did not permit this request.")
    }

    @Test("An error text is made short and plain: one line, no em dash, at most 120 characters, never empty")
    func cleanError() {
        #expect(RefreshRequestStamp.cleanError("  two\n lines\t here  ") == "two lines here")
        #expect(!RefreshRequestStamp.cleanError("a \u{2014} b").contains(emDash))
        #expect(RefreshRequestStamp.cleanError("a \u{2014} b") == "a - b")
        #expect(RefreshRequestStamp.cleanError(String(repeating: "x", count: 500)).count == 120)
        #expect(RefreshRequestStamp.cleanError("") == "unknown error")
        #expect(RefreshRequestStamp.cleanError(" \n ") == "unknown error")
    }

    @Test("The explanation is one exact sentence")
    func reportExplanation() {
        let report = BackgroundRefreshReport.make(
            availability: .unknown,
            lastRequest: nil,
            lastBackgroundRefresh: nil,
            lastTimeZoneEvent: nil,
            lastResync: nil,
            calendar: ny,
            locale: enUS
        )
        #expect(
            report.explanation
                == "iOS decides when background refreshes run, and nothing wakes Birdi when the time zone changes, so Birdi notices a change the next time it runs."
        )
        #expect(report.explanation.filter { $0 == "." }.count == 1)
        #expect(report.explanation.hasSuffix("."))
    }

    @Test("No report word contains an em dash")
    func reportHasNoEmDash() {
        let ran = makeDate(ny, 2026, 12, 20, 3, 12)
        var words: [String] = []
        for availability in [BackgroundRefreshAvailability.available, .denied, .restricted, .unknown] {
            let report = BackgroundRefreshReport.make(
                availability: availability,
                lastRequest: nil,
            lastBackgroundRefresh: ran,
                lastTimeZoneEvent: nil,
                lastResync: ResyncStamp(words: "a new day", time: ran),
                calendar: ny,
                locale: enUS
            )
            words += report.rows.map(\.label) + report.rows.map(\.value) + [report.explanation]
        }
        for word in words {
            #expect(!word.contains(emDash))
        }
    }
}

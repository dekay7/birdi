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
}

import Foundation
import Testing
@testable import BirdiCore

// Fixed zone and en_US throughout. Nothing here reads Date() or TimeZone.current.

@Suite("Bedside Mode text (BED-01)")
struct BedsideTextTests {
    private let ny = makeCalendar("America/New_York")
    private let enUS = Locale(identifier: "en_US")

    /// Newer ICU data separates the time from AM or PM with a narrow no-break space. Fold every such
    /// space to a plain one so the same expectation holds on Linux and on Apple platforms.
    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    @Test("the clock is announced with its time in the calendar's zone")
    func clockAccessibilityLabelNamesTheTime() {
        let time = makeDate(ny, 2026, 12, 22, 2, 15)
        let label = BedsideText.clockAccessibilityLabel(time: time, calendar: ny, locale: enUS)
        #expect(plain(label) == "Bedside clock, 2:15 AM")
    }

    @Test("the button and the exit action carry the documented words")
    func fixedWords() {
        #expect(BedsideText.startButtonTitle == "Start Bedside Mode")
        #expect(BedsideText.exitActionName == "Exit Bedside Mode")
    }

    @Test("the hints are plain English with no em dash")
    func hintsHaveNoEmDash() {
        let dash = "\u{2014}"
        #expect(!BedsideText.startButtonHint.contains(dash))
        #expect(!BedsideText.ringOffHint.contains(dash))
        #expect(BedsideText.startButtonHint == "Dims the screen and keeps it on until your alarm.")
        #expect(BedsideText.ringOffHint == "Turn on Ring Alarms on This Device to use Bedside Mode.")
    }
}

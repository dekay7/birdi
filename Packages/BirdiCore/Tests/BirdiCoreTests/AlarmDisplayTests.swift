import Foundation
import Testing
@testable import BirdiCore

@Suite("AlarmDisplay (WGT-01)")
struct AlarmDisplayTests {
    private let ny = makeCalendar("America/New_York")
    private let enUS = Locale(identifier: "en_US")

    /// 06:40 on a summer day in New York, as the instant the sunrise line is built from.
    private var sunrise: Date { makeDate(ny, 2026, 6, 2, 6, 40) }

    /// Newer ICU data separates the time from AM or PM with a narrow no-break space. Fold every such
    /// space to a plain one so the same expectation holds on Linux and on Apple platforms.
    private func plain(_ text: String?) -> String? {
        text?.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    // MARK: Title

    @Test func emptyAndWhitespaceLabelsFallBackToAlarm() {
        #expect(AlarmDisplay.title(label: "") == "Alarm")
        #expect(AlarmDisplay.title(label: "   ") == "Alarm")
        #expect(AlarmDisplay.title(label: " \n\t ") == "Alarm")
        #expect(AlarmDisplay.defaultTitle == "Alarm")
    }

    @Test func titleIsTrimmed() {
        #expect(AlarmDisplay.title(label: "  Gym ") == "Gym")
        #expect(AlarmDisplay.title(label: "\nGym\n") == "Gym")
    }

    @Test func emojiAndNonLatinLabelsAreKeptWhole() {
        #expect(AlarmDisplay.title(label: " 🐦 Early run ") == "🐦 Early run")
        #expect(AlarmDisplay.title(label: "起きる") == "起きる")
        #expect(AlarmDisplay.title(label: "👨‍👩‍👧 school") == "👨‍👩‍👧 school")
    }

    @Test func compactTitleKeepsWholeCharacters() {
        #expect(AlarmDisplay.compactTitle(label: "Gym") == "Gym")
        #expect(AlarmDisplay.compactTitle(label: "") == "Alarm")
        #expect(AlarmDisplay.compactTitle(label: "Morning run") == "Morning ")
        // Eight Characters, not eight scalars: a family emoji is one Character of several scalars.
        let family = "👨‍👩‍👧"
        #expect(AlarmDisplay.compactTitle(label: String(repeating: family, count: 9)) == String(repeating: family, count: 8))
        #expect(AlarmDisplay.compactTitle(label: "🐦🐦🐦🐦🐦🐦🐦🐦🐦") == "🐦🐦🐦🐦🐦🐦🐦🐦")
    }

    // MARK: Sunrise line

    @Test func nilSunriseHasNoLine() {
        #expect(AlarmDisplay.sunriseLine(sunriseTime: nil, calendar: ny, locale: enUS) == nil)
    }

    @Test func sunriseLineFormatsInTheCalendarsTimeZone() {
        let line = AlarmDisplay.sunriseLine(sunriseTime: sunrise, calendar: ny, locale: enUS)
        #expect(plain(line) == "Sunrise from 6:40 AM")
    }

    @Test func sunriseLineFollowsTheLocale() {
        let line = AlarmDisplay.sunriseLine(sunriseTime: sunrise, calendar: ny, locale: Locale(identifier: "en_GB"))
        #expect(plain(line) == "Sunrise from 06:40")
    }

    // MARK: Challenge line

    @Test func challengeLineOnlyWhenOn() {
        #expect(AlarmDisplay.challengeLine(hasChallenge: false) == nil)
        #expect(AlarmDisplay.challengeLine(hasChallenge: true) == "Wake-up challenge on")
    }

    // MARK: Ordering and absent lines

    @Test func linesAreTitleThenSunriseThenChallenge() {
        let lines = AlarmDisplay.lines(label: "Gym", sunriseTime: sunrise, hasChallenge: true, calendar: ny, locale: enUS)
        #expect(lines.count == 3)
        #expect(lines[0] == "Gym")
        #expect(plain(lines[1]) == "Sunrise from 6:40 AM")
        #expect(lines[2] == "Wake-up challenge on")
    }

    @Test func absentLinesAreOmittedWithoutReordering() {
        let onlySunrise = AlarmDisplay.lines(label: "Gym", sunriseTime: sunrise, hasChallenge: false, calendar: ny, locale: enUS)
        #expect(onlySunrise.count == 2)
        #expect(plain(onlySunrise[1]) == "Sunrise from 6:40 AM")

        let onlyChallenge = AlarmDisplay.lines(label: "Gym", sunriseTime: nil, hasChallenge: true, calendar: ny, locale: enUS)
        #expect(onlyChallenge == ["Gym", "Wake-up challenge on"])

        let neither = AlarmDisplay.lines(label: "Gym", sunriseTime: nil, hasChallenge: false, calendar: ny, locale: enUS)
        #expect(neither == ["Gym"])
    }

    @Test func emptyLabelStillGivesATitleLine() {
        let lines = AlarmDisplay.lines(label: "  ", sunriseTime: nil, hasChallenge: false, calendar: ny, locale: enUS)
        #expect(lines == ["Alarm"])
    }

    @Test func defaultMetadataValuesMatchNilMetadata() {
        // The widget treats nil metadata as BirdiAlarmMetadata(): empty label, no sunrise, no challenge.
        let lines = AlarmDisplay.lines(label: "", sunriseTime: nil, hasChallenge: false, calendar: ny, locale: enUS)
        #expect(lines == ["Alarm"])
    }

    // MARK: Copy rules

    @Test func noReturnedStringContainsAnEmDash() {
        let dash = "\u{2014}"
        let all = AlarmDisplay.lines(label: "Gym", sunriseTime: sunrise, hasChallenge: true, calendar: ny, locale: enUS)
            + [AlarmDisplay.defaultTitle, AlarmDisplay.title(label: ""), AlarmDisplay.compactTitle(label: "")]
        for text in all {
            #expect(!text.contains(dash))
        }
    }
}

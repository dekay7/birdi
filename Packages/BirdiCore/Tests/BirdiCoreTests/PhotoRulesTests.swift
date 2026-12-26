import Foundation
import Testing
@testable import BirdiCore

// All zones are explicit. Nothing here reads Date() or TimeZone.current.

@Suite("Photo date rule (HS-07, D-19)")
struct PhotoRulesTests {
    private let utc = TimeZone(identifier: "UTC")!
    private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    /// 2026-12-29 07:03:00 at +05:30, which is 01:33:00 UTC.
    private var indiaInstant: Date { makeDate(makeCalendar("UTC"), 2026, 12, 29, 1, 33) }

    private func capture(_ original: String?, _ offset: String? = nil, _ zone: TimeZone? = nil) -> Date? {
        PhotoRules.captureDate(original: original, offset: offset, timeZone: zone ?? utc)
    }

    // MARK: Parsing

    @Test func anOffsetDecidesTheInstantWhateverTheZoneIs() {
        #expect(capture("2026:12:29 07:03:00", "+05:30", utc) == indiaInstant)
        #expect(capture("2026:12:29 07:03:00", "+05:30", tokyo) == indiaInstant)
        #expect(capture("2026:12:28 17:33:00", "-08:00", tokyo) == indiaInstant)
        #expect(capture("2026:12:29 15:33:00", "+14:00") == indiaInstant)
    }

    @Test func withoutAValidOffsetTheZoneDecides() {
        let expected = makeDate(makeCalendar("Asia/Tokyo"), 2026, 12, 29, 7, 3)
        for offset in [nil, "", "Z", "+5:30", "05:30", "+0530", "+15:00", "+05:60", "+05:30 ", "   :  ", "+-1:00"] {
            #expect(capture("2026:12:29 07:03:00", offset, tokyo) == expected, "\(offset ?? "nil")")
        }
    }

    @Test func aMissingOrUnreadableDateIsNil() {
        for original in [nil, "", "0000:00:00 00:00:00", "yesterday", "2026-12-29 07:03:00", "2026:13:01 07:03:00"] {
            #expect(capture(original, "+05:30") == nil, "\(original ?? "nil")")
        }
    }

    @Test func anOffsetSettlesTheRepeatedHourOfADSTChange() {
        // New York repeats 01:00 to 02:00 on 2026-11-01.
        let zone = TimeZone(identifier: "America/New_York")!
        let calendar = makeCalendar("UTC")
        #expect(capture("2026:11:01 01:30:00", "-04:00", zone) == makeDate(calendar, 2026, 11, 1, 5, 30))
        #expect(capture("2026:11:01 01:30:00", "-05:00", zone) == makeDate(calendar, 2026, 11, 1, 6, 30))
    }

    // MARK: Window

    @Test func theVerdictAcceptsFromTheLimitToSixtySecondsAhead() {
        let limit = indiaInstant
        let now = limit.addingTimeInterval(300)
        func verdict(_ taken: Date?) -> PhotoDateVerdict {
            PhotoRules.verdict(taken: taken, notBefore: limit, now: now)
        }
        #expect(verdict(limit) == .accepted)
        #expect(verdict(limit.addingTimeInterval(-1)) == .tooOld)
        #expect(verdict(now.addingTimeInterval(60)) == .accepted)
        #expect(verdict(now.addingTimeInterval(61)) == .future)
        #expect(verdict(nil) == .noDate)
    }

    @Test func theLimitIsTheAlarmTimeOnceItHasArrived() {
        let alarm = indiaInstant
        let opened = alarm.addingTimeInterval(-600)
        #expect(PhotoRules.notBefore(alarmTime: alarm, earlyOpenedAt: nil, now: alarm.addingTimeInterval(-60)) == alarm)
        #expect(PhotoRules.notBefore(alarmTime: alarm, earlyOpenedAt: opened, now: alarm) == alarm)
        #expect(PhotoRules.notBefore(alarmTime: alarm, earlyOpenedAt: opened, now: alarm.addingTimeInterval(5)) == alarm)
    }

    @Test func beforeTheAlarmAnEarlyChallengeCountsFromTheSecondItWasOpened() {
        let calendar = makeCalendar("UTC")
        let alarm = makeDate(calendar, 2026, 12, 29, 6, 30)
        let second = makeDate(calendar, 2026, 12, 29, 6, 20, 10)
        let now = second.addingTimeInterval(30)
        let limit = PhotoRules.notBefore(alarmTime: alarm, earlyOpenedAt: second.addingTimeInterval(0.7), now: now)
        #expect(limit == second)
        // EXIF has no fractions, so a photo taken in the same second is accepted.
        let taken = capture("2026:12:29 06:20:10")
        #expect(PhotoRules.verdict(taken: taken, notBefore: limit, now: now) == .accepted)
    }
}

import Foundation
import Testing
@testable import BirdiCore

// The words and the slide math of the Active Alarm view (ACT-04, D-11). Both are pure: the caller passes the
// moment, the calendar and the locale, and the drag distances.

@Suite("Active Alarm text (ACT-04)")
struct ActiveAlarmTextTests {
    private func newYork() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    /// 06:30 on Tuesday 2026-12-22 in New York.
    private func sixThirty() -> Date {
        newYork().date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 6, minute: 30))!
    }

    @Test("an empty or blank label reads Alarm, a real one is trimmed")
    func label() {
        #expect(ActiveAlarmText.label(nil) == "Alarm")
        #expect(ActiveAlarmText.label("") == "Alarm")
        #expect(ActiveAlarmText.label("  ") == "Alarm")
        #expect(ActiveAlarmText.label(" \n ") == "Alarm")
        #expect(ActiveAlarmText.label(" Gym ") == "Gym")
        #expect(ActiveAlarmText.label("Gym") == "Gym")
    }

    @Test("the title of the control is Slide to Wake")
    func title() {
        #expect(ActiveAlarmText.slideTitle == "Slide to Wake")
    }

    @Test("a 12-hour locale gives digits without the day period, and the day period apart")
    func twelveHour() {
        let parts = ActiveAlarmText.timeParts(
            sixThirty(), calendar: newYork(), locale: Locale(identifier: "en_US")
        )
        #expect(parts.time == "6:30")
        #expect(parts.dayPeriod == "AM")
    }

    @Test("a 24-hour locale gives two-digit hours and no day period")
    func twentyFourHour() {
        let parts = ActiveAlarmText.timeParts(
            sixThirty(), calendar: newYork(), locale: Locale(identifier: "de_DE")
        )
        #expect(parts.time == "06:30")
        #expect(parts.dayPeriod == nil)
    }

    @Test("the afternoon reads PM and the time is shown in the calendar's zone")
    func afternoonAndZone() {
        // 18:45 in New York is 23:45 UTC; a Tokyo calendar would read it as the next morning.
        let date = newYork().date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 18, minute: 45))!
        let york = ActiveAlarmText.timeParts(date, calendar: newYork(), locale: Locale(identifier: "en_US"))
        #expect(york.time == "6:45")
        #expect(york.dayPeriod == "PM")

        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let tokyoParts = ActiveAlarmText.timeParts(date, calendar: tokyo, locale: Locale(identifier: "en_US"))
        #expect(tokyoParts.time == "8:45")
        #expect(tokyoParts.dayPeriod == "AM")
    }
}

@Suite("Slide to Wake math (D-11, T-02-19)")
struct SlideToWakeMathTests {
    @Test("progress is 0 at the start and 1 at the end of the knob's travel")
    func endpoints() {
        // Track 300 wide, knob 60 wide: the knob travels 240.
        #expect(SlideToWakeMath.progress(translation: 0, trackWidth: 300, knobWidth: 60) == 0)
        #expect(SlideToWakeMath.progress(translation: 240, trackWidth: 300, knobWidth: 60) == 1)
        #expect(SlideToWakeMath.progress(translation: 120, trackWidth: 300, knobWidth: 60) == 0.5)
    }

    @Test("progress clamps below 0 and above 1")
    func clamps() {
        #expect(SlideToWakeMath.progress(translation: -50, trackWidth: 300, knobWidth: 60) == 0)
        #expect(SlideToWakeMath.progress(translation: 900, trackWidth: 300, knobWidth: 60) == 1)
    }

    @Test("a track with no room to travel never completes")
    func noTravel() {
        #expect(SlideToWakeMath.progress(translation: 100, trackWidth: 60, knobWidth: 60) == 0)
        #expect(SlideToWakeMath.progress(translation: 100, trackWidth: 40, knobWidth: 60) == 0)
        #expect(SlideToWakeMath.progress(translation: .nan, trackWidth: 300, knobWidth: 60) == 0)
    }

    @Test("completion is at 85 percent of the travel, not before")
    func completion() {
        #expect(SlideToWakeMath.completionFraction == 0.85)
        #expect(!SlideToWakeMath.isComplete(0))
        #expect(!SlideToWakeMath.isComplete(0.84))
        #expect(SlideToWakeMath.isComplete(0.85))
        #expect(SlideToWakeMath.isComplete(1))
    }
}

import Foundation
import Testing
@testable import BirdiCore

// All calendars carry an explicit time zone. Nothing here reads Date() or TimeZone.current.

func makeCalendar(_ identifier: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: identifier)!
    return calendar
}

func makeDate(
    _ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0
) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
}

func parts(_ date: Date, _ calendar: Calendar) -> (day: Int, hour: Int, minute: Int, weekday: Int) {
    let c = calendar.dateComponents([.day, .hour, .minute, .weekday], from: date)
    return (c.day!, c.hour!, c.minute!, c.weekday!)
}

func offsetHours(_ date: Date, _ calendar: Calendar) -> Int {
    calendar.timeZone.secondsFromGMT(for: date) / 3600
}

@Suite("Occurrence calculator")
struct OccurrenceTests {
    // MARK: DST (SCHED-01)

    @Test func springForwardNewYork() {
        let ny = makeCalendar("America/New_York")
        let start = makeDate(ny, 2026, 3, 7, 12)
        let result = nextFireDate(after: start, hour: 2, minute: 30, weekday: nil, calendar: ny)!
        let p = parts(result, ny)
        #expect(p.day == 8 && p.hour == 3 && p.minute == 0)
        #expect(offsetHours(result, ny) == -4)
    }

    @Test func fallBackNewYorkFiresOnce() {
        let ny = makeCalendar("America/New_York")
        let start = makeDate(ny, 2026, 10, 31, 12)
        let first = nextFireDate(after: start, hour: 1, minute: 30, weekday: nil, calendar: ny)!
        let p1 = parts(first, ny)
        #expect(p1.day == 1 && p1.hour == 1 && p1.minute == 30)
        #expect(offsetHours(first, ny) == -4)

        let second = nextFireDate(after: first, hour: 1, minute: 30, weekday: nil, calendar: ny)!
        let p2 = parts(second, ny)
        #expect(p2.day == 2 && p2.hour == 1 && p2.minute == 30)
        #expect(offsetHours(second, ny) == -5)
    }

    @Test func springForwardSouthernHemisphereSydney() {
        let sydney = makeCalendar("Australia/Sydney")
        let start = makeDate(sydney, 2026, 10, 3, 12)
        let result = nextFireDate(after: start, hour: 2, minute: 30, weekday: nil, calendar: sydney)!
        let p = parts(result, sydney)
        #expect(p.day == 4 && p.hour == 3 && p.minute == 0)
    }

    @Test func halfHourOffsetKolkataDailyWindow() {
        let kolkata = makeCalendar("Asia/Kolkata")
        let now = makeDate(kolkata, 2026, 6, 1, 12)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7])
        let end = windowEnd(from: now, policy: .standard, calendar: kolkata)
        let result = primaryOccurrences(for: spec, after: now, through: end, calendar: kolkata)
        #expect(result.count == 14)
        for occurrence in result {
            let p = parts(occurrence.fireDate, kolkata)
            #expect(p.hour == 7 && p.minute == 0)
        }
    }

    // MARK: Repeat masks (SCHED-02)

    @Test func weekdayMaskExcludesWeekend() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 6, 1, 12) // Monday
        #expect(parts(now, ny).weekday == 2)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [2, 3, 4, 5, 6])
        let end = windowEnd(from: now, policy: .standard, calendar: ny)
        let result = primaryOccurrences(for: spec, after: now, through: end, calendar: ny)
        #expect(result.count == 10)
        for occurrence in result {
            let weekday = parts(occurrence.fireDate, ny).weekday
            #expect(weekday != 1 && weekday != 7)
        }
    }

    @Test func weekendMaskOnlySundayAndSaturday() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 6, 1, 12)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [1, 7])
        let end = windowEnd(from: now, policy: .standard, calendar: ny)
        let result = primaryOccurrences(for: spec, after: now, through: end, calendar: ny)
        #expect(result.count == 4)
        for occurrence in result {
            let weekday = parts(occurrence.fireDate, ny).weekday
            #expect(weekday == 1 || weekday == 7)
        }
    }

    @Test func resultsAreSortedAndPrimary() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 6, 1, 12)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [7, 1, 3])
        let end = windowEnd(from: now, policy: .standard, calendar: ny)
        let result = primaryOccurrences(for: spec, after: now, through: end, calendar: ny)
        #expect(result.map(\.fireDate) == result.map(\.fireDate).sorted())
        #expect(result.allSatisfy { $0.kind == .primary && $0.originalFireDate == $0.fireDate })
    }

    @Test func disabledAlarmYieldsNothing() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 6, 1, 12)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [2], isEnabled: false)
        let end = windowEnd(from: now, policy: .standard, calendar: ny)
        #expect(primaryOccurrences(for: spec, after: now, through: end, calendar: ny).isEmpty)
    }

    // MARK: One-time alarms

    @Test func oneTimeAlarmPassedTodayFiresTomorrow() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 6, 1, 12)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [])
        let end = windowEnd(from: now, policy: .standard, calendar: ny)
        let result = primaryOccurrences(for: spec, after: now, through: end, calendar: ny)
        #expect(result.count == 1)
        let p = parts(result[0].fireDate, ny)
        #expect(p.day == 2 && p.hour == 7 && p.minute == 0)
    }

    @Test func oneTimeAlarmExactlyAtNowFiresTomorrow() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 6, 1, 7, 0)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [])
        let end = windowEnd(from: now, policy: .standard, calendar: ny)
        let result = primaryOccurrences(for: spec, after: now, through: end, calendar: ny)
        #expect(result.count == 1)
        #expect(parts(result[0].fireDate, ny).day == 2)
    }

    // MARK: Window boundary

    @Test func windowEndUsesCalendarDaysAcrossSpringForward() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 3, 1, 7)
        let end = windowEnd(from: now, policy: .standard, calendar: ny)
        #expect(end == makeDate(ny, 2026, 3, 15, 7))
        // Adding 14 x 86,400 s would land at 08:00 local; this must not.
        #expect(end != now.addingTimeInterval(14 * 86_400))
    }

    @Test func occurrenceExactlyAtWindowEndIsIncluded() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 3, 1, 7)
        let end = windowEnd(from: now, policy: .standard, calendar: ny)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7])
        let result = primaryOccurrences(for: spec, after: now, through: end, calendar: ny)
        #expect(result.count == 14)
        #expect(result.last?.fireDate == end)
        #expect(result.first.map { parts($0.fireDate, ny).day } == 2)
    }

    // MARK: Time zone change

    @Test func timeZoneChangeMovesWallClockToNewZone() {
        let ny = makeCalendar("America/New_York")
        let london = makeCalendar("Europe/London")
        let now = makeDate(ny, 2026, 6, 1, 12)
        let spec = AlarmSpec(hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7])

        let inNY = primaryOccurrences(
            for: spec, after: now, through: windowEnd(from: now, policy: .standard, calendar: ny), calendar: ny
        )
        let inLondon = primaryOccurrences(
            for: spec, after: now, through: windowEnd(from: now, policy: .standard, calendar: london), calendar: london
        )
        #expect(!inLondon.isEmpty)
        for occurrence in inLondon {
            let p = parts(occurrence.fireDate, london)
            #expect(p.hour == 7 && p.minute == 0)
        }
        // Same wall clock, different absolute instants.
        let nyDates = Set(inNY.map(\.fireDate))
        #expect(inLondon.allSatisfy { !nyDates.contains($0.fireDate) })
    }

    // MARK: Out-of-range stored values (T-01-01)

    @Test func outOfRangeValuesAreClampedOrDropped() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 6, 1, 12)
        let end = windowEnd(from: now, policy: .standard, calendar: ny)

        // hour 25 -> 23, minute -3 -> 0
        let clamped = nextFireDate(after: now, hour: 25, minute: -3, weekday: nil, calendar: ny)!
        let p = parts(clamped, ny)
        #expect(p.hour == 23 && p.minute == 0)

        // weekday 9 is dropped, weekday 2 (Monday) stays
        let mixed = AlarmSpec(hour: 7, minute: 0, repeatDays: [9, 2])
        let result = primaryOccurrences(for: mixed, after: now, through: end, calendar: ny)
        #expect(result.count == 2)
        #expect(result.allSatisfy { parts($0.fireDate, ny).weekday == 2 })

        // only invalid weekdays: nothing is scheduled
        let invalid = AlarmSpec(hour: 7, minute: 0, repeatDays: [9, 0, -1])
        #expect(primaryOccurrences(for: invalid, after: now, through: end, calendar: ny).isEmpty)
    }

    // MARK: Contract defaults

    @Test func alarmSpecDefaults() {
        let spec = AlarmSpec()
        #expect(spec.hour == 7 && spec.minute == 0)
        #expect(spec.repeatDays.isEmpty && spec.isOneTime)
        #expect(spec.isEnabled && spec.skippedOccurrence == nil)
        #expect(spec.sunriseEnabled && spec.sunriseDurationMinutes == 20)
        #expect(!spec.wakeUpCheckEnabled && spec.wakeUpCheckDelayMinutes == 5)
        #expect(spec.toneID == "crisp_chime")
        #expect(WindowPolicy.standard == WindowPolicy(windowDays: 14, maxScheduledAlarms: 64, maxWakeUpChecks: 32))
    }
}

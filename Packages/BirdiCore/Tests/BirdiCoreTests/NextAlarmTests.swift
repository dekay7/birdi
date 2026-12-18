import Foundation
import Testing
@testable import BirdiCore

// Fixed dates and an explicit America/New_York calendar throughout. Helpers live in OccurrenceTests.swift.
// 2026-12-21 is a Monday, 2026-12-22 a Tuesday.

private let ny = makeCalendar("America/New_York")

private func id(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

private func weekdays(
    _ n: Int, hour: Int, minute: Int, configure: (inout AlarmSpec) -> Void = { _ in }
) -> AlarmSpec {
    var spec = AlarmSpec(id: id(n), hour: hour, minute: minute, repeatDays: [2, 3, 4, 5, 6])
    configure(&spec)
    return spec
}

private func summary(
    _ specs: [AlarmSpec], now: Date, handled: HandledOccurrences = .none
) -> NextAlarmSummary? {
    nextAlarmSummary(specs: specs, now: now, calendar: ny, handled: handled)
}

@Suite("I'm Up window (D-03, ACT-02)")
struct ImUpWindowTests {
    private let fire = makeDate(ny, 2026, 12, 22, 7)

    @Test func windowStartFollowsSunriseDuration() {
        let twenty = AlarmSpec(sunriseEnabled: true, sunriseDurationMinutes: 20)
        let ten = AlarmSpec(sunriseEnabled: true, sunriseDurationMinutes: 10)
        #expect(imUpWindowStart(fireDate: fire, spec: twenty) == fire.addingTimeInterval(-20 * 60))
        #expect(imUpWindowStart(fireDate: fire, spec: ten) == fire.addingTimeInterval(-10 * 60))
    }

    @Test func windowIsThirtyMinutesWhenSunriseIsOff() {
        let spec = AlarmSpec(sunriseEnabled: false, sunriseDurationMinutes: 10)
        #expect(imUpWindowStart(fireDate: fire, spec: spec) == fire.addingTimeInterval(-30 * 60))
    }

    @Test func availabilityBoundaries() {
        let spec = AlarmSpec(sunriseEnabled: true, sunriseDurationMinutes: 20)
        let start = imUpWindowStart(fireDate: fire, spec: spec)
        #expect(isImUpAvailable(now: start, fireDate: fire, spec: spec))
        #expect(!isImUpAvailable(now: start.addingTimeInterval(-1), fireDate: fire, spec: spec))
        #expect(isImUpAvailable(now: fire.addingTimeInterval(-1), fireDate: fire, spec: spec))
        #expect(!isImUpAvailable(now: fire, fireDate: fire, spec: spec))
    }

    @Test func windowAcrossSpringForwardIsExactlyThirtyMinutes() {
        // 03:10 EDT on 2026-03-08, so the window opens at 01:40 EST: 90 wall-clock minutes earlier
        // but exactly 1800 elapsed seconds.
        let spec = AlarmSpec(sunriseEnabled: false)
        let fireDate = makeDate(ny, 2026, 3, 8, 3, 10)
        let start = imUpWindowStart(fireDate: fireDate, spec: spec)
        #expect(fireDate.timeIntervalSince(start) == 1800)
        let p = parts(start, ny)
        #expect(p.hour == 1 && p.minute == 40)
        #expect(isImUpAvailable(now: start, fireDate: fireDate, spec: spec))
        #expect(!isImUpAvailable(now: start.addingTimeInterval(-1), fireDate: fireDate, spec: spec))
    }
}

@Suite("Next Alarm summary (D-01, D-04, HOME-02)")
struct NextAlarmSummaryTests {
    @Test func picksTheSoonestAlarmAcrossAll() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let late = weekdays(1, hour: 7, minute: 0)
        let early = weekdays(2, hour: 6, minute: 30)
        let result = summary([late, early], now: now)
        #expect(result?.upcoming?.alarmID == early.id)
        #expect(result?.upcoming?.fireDate == makeDate(ny, 2026, 12, 22, 6, 30))
        #expect(result?.upcoming?.kind == .primary)
    }

    @Test func flagsReferToTheUpcomingOccurrenceOnly() {
        // 06:15 Tuesday: 06:30's window (20 min) is open, 07:00's window (10 min) is not.
        // 07:00 holds a pending skip for Wednesday, so it could not be skipped itself.
        let now = makeDate(ny, 2026, 12, 22, 6, 15)
        let early = weekdays(1, hour: 6, minute: 30) { $0.sunriseDurationMinutes = 20 }
        let late = weekdays(2, hour: 7, minute: 0) {
            $0.sunriseDurationMinutes = 10
            $0.skippedOccurrence = makeDate(ny, 2026, 12, 23, 7)
        }
        let result = summary([late, early], now: now)
        #expect(result?.upcoming?.alarmID == early.id)
        #expect(result?.canSkip == true)
        #expect(result?.isImUpAvailable == true)
        #expect(result?.imUpWindowStart == makeDate(ny, 2026, 12, 22, 6, 10))
        #expect(result?.sunriseStart == makeDate(ny, 2026, 12, 22, 6, 10))
        // The other alarm's pending skip is still reported, with Undo (D-01).
        #expect(result?.skipped?.alarmID == late.id)
        #expect(result?.skipped?.fireDate == makeDate(ny, 2026, 12, 23, 7))
    }

    @Test func isImUpAvailableIsFalseOutsideTheWindow() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let result = summary([weekdays(1, hour: 7, minute: 0)], now: now)
        #expect(result?.isImUpAvailable == false)
        #expect(result?.canSkip == true)
    }

    @Test func skippedOccurrenceIsReportedAndUpcomingMovesPast() {
        // A skips Tuesday 07:00; B rings Tuesday 07:30.
        let now = makeDate(ny, 2026, 12, 21, 12)
        let tuesdaySeven = makeDate(ny, 2026, 12, 22, 7)
        let a = weekdays(1, hour: 7, minute: 0) { $0.skippedOccurrence = tuesdaySeven }
        let b = weekdays(2, hour: 7, minute: 30)
        let result = summary([a, b], now: now)
        #expect(result?.skipped?.alarmID == a.id)
        #expect(result?.skipped?.fireDate == tuesdaySeven)
        #expect(result?.upcoming?.alarmID == b.id)
        #expect(result?.upcoming?.fireDate == makeDate(ny, 2026, 12, 22, 7, 30))
    }

    @Test func skippedOnlyWhenTheOnlyAlarmIsSkipped() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let tuesdaySeven = makeDate(ny, 2026, 12, 22, 7)
        let a = weekdays(1, hour: 7, minute: 0) { $0.skippedOccurrence = tuesdaySeven }
        let result = summary([a], now: now)
        #expect(result?.skipped?.fireDate == tuesdaySeven)
        // The next real ring is Wednesday, shown at the same time as the skip (HOME-02).
        #expect(result?.upcoming?.fireDate == makeDate(ny, 2026, 12, 23, 7))
        #expect(result?.canSkip == false)
    }

    @Test func earliestPendingSkipAcrossAlarmsIsShown() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let a = weekdays(1, hour: 8, minute: 0) { $0.skippedOccurrence = makeDate(ny, 2026, 12, 22, 8) }
        let b = weekdays(2, hour: 6, minute: 0) { $0.skippedOccurrence = makeDate(ny, 2026, 12, 22, 6) }
        let result = summary([a, b], now: now)
        #expect(result?.skipped?.alarmID == b.id)
    }

    @Test func dismissedEarlyOccurrenceIsNotUpcoming() {
        let now = makeDate(ny, 2026, 12, 22, 6, 45)
        let spec = weekdays(1, hour: 7, minute: 0)
        let tuesday = makeDate(ny, 2026, 12, 22, 7)
        let handled = HandledOccurrences(
            dismissedEarly: [OccurrenceRef(alarmID: spec.id, originalFireDate: tuesday)]
        )
        let result = summary([spec], now: now, handled: handled)
        #expect(result?.upcoming?.fireDate == makeDate(ny, 2026, 12, 23, 7))
        #expect(result?.skipped == nil)
    }

    @Test func sunriseStartIsNilWhenSunriseIsOff() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let off = weekdays(1, hour: 7, minute: 0) { $0.sunriseEnabled = false }
        let result = summary([off], now: now)
        #expect(result?.sunriseStart == nil)
        #expect(result?.imUpWindowStart == makeDate(ny, 2026, 12, 22, 6, 30))

        let on = weekdays(1, hour: 7, minute: 0) { $0.sunriseDurationMinutes = 15 }
        #expect(summary([on], now: now)?.sunriseStart == makeDate(ny, 2026, 12, 22, 6, 45))
    }

    @Test func ignoresDisabledAlarms() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let disabled = weekdays(1, hour: 6, minute: 0) { $0.isEnabled = false }
        let enabled = weekdays(2, hour: 7, minute: 0)
        #expect(summary([disabled, enabled], now: now)?.upcoming?.alarmID == enabled.id)
    }

    @Test func nilWhenAllAlarmsAreDisabledOrThereAreNone() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let disabled = weekdays(1, hour: 6, minute: 0) { $0.isEnabled = false }
        #expect(summary([disabled], now: now) == nil)
        #expect(summary([], now: now) == nil)
    }

    @Test func tiesBreakByAlarmID() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let first = weekdays(1, hour: 7, minute: 0)
        let second = weekdays(2, hour: 7, minute: 0)
        #expect(summary([second, first], now: now)?.upcoming?.alarmID == first.id)
    }
}

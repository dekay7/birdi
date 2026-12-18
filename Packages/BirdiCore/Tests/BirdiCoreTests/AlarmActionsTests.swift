import Foundation
import Testing
@testable import BirdiCore

// Fixed dates and an explicit America/New_York calendar throughout. Helpers live in OccurrenceTests.swift.
// 2026-12-21 is a Monday.

private let ny = makeCalendar("America/New_York")

private func weekdayAlarm(_ configure: (inout AlarmSpec) -> Void = { _ in }) -> AlarmSpec {
    var spec = AlarmSpec(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
        hour: 7,
        minute: 0,
        repeatDays: [2, 3, 4, 5, 6]
    )
    configure(&spec)
    return spec
}

private func desiredPrimaries(_ spec: AlarmSpec, now: Date) -> [Date] {
    desiredOccurrences(
        specs: [spec], now: now, calendar: ny, policy: .standard, handled: .none, includeWakeUpChecks: false
    ).map(\.fireDate)
}

@Suite("Alarm actions: skip, undo, edit, toggle")
struct AlarmActionsTests {
    // Tracer: skip and undo proven end to end through desiredOccurrences (ACT-01, D-01).
    @Test func skipNextThenUndoThroughDesiredSet() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let tuesday = makeDate(ny, 2026, 12, 22, 7)
        let wednesday = makeDate(ny, 2026, 12, 23, 7)

        let spec = weekdayAlarm()
        let before = desiredPrimaries(spec, now: now)
        #expect(before.first == tuesday)

        let skipped = skipNext(spec, now: now, calendar: ny)
        #expect(skipped.skippedOccurrence == tuesday)
        #expect(skipped.isEnabled)

        let during = desiredPrimaries(skipped, now: now)
        #expect(!during.contains(tuesday))
        #expect(during.first == wednesday)
        // Exactly the Tuesday occurrence is missing; every later one stays.
        #expect(during == before.filter { $0 != tuesday })

        let restored = undoSkip(skipped)
        #expect(restored.skippedOccurrence == nil)
        #expect(desiredPrimaries(restored, now: now) == before)
    }

    @Test func canSkipNextIsFalseWhileSkipPending() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let tuesday = makeDate(ny, 2026, 12, 22, 7)
        #expect(canSkipNext(weekdayAlarm(), now: now))
        #expect(!canSkipNext(weekdayAlarm { $0.skippedOccurrence = tuesday }, now: now))
        // Once the skipped time has passed (equal to now, or earlier) a new skip is allowed again.
        #expect(canSkipNext(weekdayAlarm { $0.skippedOccurrence = now }, now: now))
        #expect(canSkipNext(weekdayAlarm { $0.skippedOccurrence = now.addingTimeInterval(-60) }, now: now))
    }

    @Test func canSkipNextIsFalseWhenDisabled() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        #expect(!canSkipNext(weekdayAlarm { $0.isEnabled = false }, now: now))
    }

    @Test func skipNextReturnsSpecUnchangedWhenNotAllowed() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let tuesday = makeDate(ny, 2026, 12, 22, 7)
        let pending = weekdayAlarm { $0.skippedOccurrence = tuesday }
        #expect(skipNext(pending, now: now, calendar: ny) == pending)

        let disabled = weekdayAlarm { $0.isEnabled = false }
        #expect(skipNext(disabled, now: now, calendar: ny) == disabled)
    }

    @Test func skipNextOnOneTimeAlarmDisablesIt() {
        let now = makeDate(ny, 2026, 12, 21, 12)
        let oneTime = AlarmSpec(hour: 7, minute: 0, repeatDays: [])
        let result = skipNext(oneTime, now: now, calendar: ny)
        #expect(result.isEnabled == false)
        #expect(result.skippedOccurrence == nil)
        #expect(desiredPrimaries(result, now: now).isEmpty)
    }

    @Test func skipNextAfterPreviousSkipPassedSkipsTheNewNextOccurrence() {
        // The old skip (Tuesday) has passed; now is Tuesday 12:00, so the next is Wednesday 07:00.
        let now = makeDate(ny, 2026, 12, 22, 12)
        let oldSkip = makeDate(ny, 2026, 12, 22, 7)
        let spec = weekdayAlarm { $0.skippedOccurrence = oldSkip }
        let result = skipNext(spec, now: now, calendar: ny)
        #expect(result.skippedOccurrence == makeDate(ny, 2026, 12, 23, 7))
    }

    @Test func clearingExpiredSkipClearsEqualAndPastKeepsFuture() {
        let now = makeDate(ny, 2026, 12, 22, 7)
        #expect(clearingExpiredSkip(weekdayAlarm { $0.skippedOccurrence = now }, now: now).skippedOccurrence == nil)
        #expect(
            clearingExpiredSkip(weekdayAlarm { $0.skippedOccurrence = now.addingTimeInterval(-1) }, now: now)
                .skippedOccurrence == nil
        )
        let future = now.addingTimeInterval(1)
        #expect(
            clearingExpiredSkip(weekdayAlarm { $0.skippedOccurrence = future }, now: now).skippedOccurrence == future
        )
        #expect(clearingExpiredSkip(weekdayAlarm(), now: now).skippedOccurrence == nil)
    }

    @Test func applyingEditClearsPendingSkip() {
        let tuesday = makeDate(ny, 2026, 12, 22, 7)
        var edited = weekdayAlarm { $0.skippedOccurrence = tuesday }
        edited.hour = 6
        let result = applyingEdit(edited)
        #expect(result.skippedOccurrence == nil)
        #expect(result.hour == 6)
    }

    @Test func settingEnabledClearsPendingSkipInBothDirections() {
        let tuesday = makeDate(ny, 2026, 12, 22, 7)
        let spec = weekdayAlarm { $0.skippedOccurrence = tuesday }

        let off = settingEnabled(spec, false)
        #expect(off.isEnabled == false)
        #expect(off.skippedOccurrence == nil)

        let on = settingEnabled(spec, true)
        #expect(on.isEnabled == true)
        #expect(on.skippedOccurrence == nil)
    }
}

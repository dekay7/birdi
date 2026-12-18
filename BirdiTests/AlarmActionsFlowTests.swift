import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// Skip Next, Undo, I'm Up and expired-skip clearing, run through the library, the scheduler and the
/// recorder on the fake engine (ACT-01, ACT-02, ACT-03, SCHED-05, D-01, D-03, D-04).
///
/// The clock starts on Monday 2026-12-21 12:00 in New York. The default alarm is 07:00 Monday to Friday
/// with a 20 minute sunrise, so its next occurrence is Tuesday 2026-12-22 07:00.
@MainActor
final class AlarmActionsFlowTests: XCTestCase {
    private func oneTimeDraft() -> AlarmDraft {
        var draft = AlarmDraft.newAlarm()
        draft.repeatDays = []
        return draft
    }

    /// Fire dates of what the fake engine holds, soonest first.
    private func scheduledDates(_ r: RecorderHarness) -> [Date] {
        r.h.engine.scheduled.values.map(\.fireDate).sorted()
    }

    // MARK: Skip Next (ACT-01, D-04)

    func testSkipNextCancelsOnlyTheNextOccurrenceOfARepeatingAlarm() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        XCTAssertEqual(r.h.engine.scheduled.count, 10)

        let tuesday7 = r.date(day: 22, hour: 7)
        await r.library.skipNext(alarm)

        let dates = scheduledDates(r)
        XCTAssertEqual(dates.count, 9)
        XCTAssertFalse(dates.contains(tuesday7))
        XCTAssertTrue(dates.contains(r.date(day: 23, hour: 7)))
        XCTAssertEqual(dates.first, r.date(day: 23, hour: 7))
        XCTAssertEqual(alarm.skippedOccurrence, tuesday7)
        XCTAssertTrue(alarm.isEnabled)
    }

    func testUndoSkipPutsTheSkippedOccurrenceBack() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        let tuesday7 = r.date(day: 22, hour: 7)
        await r.library.skipNext(alarm)
        XCTAssertFalse(scheduledDates(r).contains(tuesday7))

        await r.library.undoSkip(alarm)

        XCTAssertNil(alarm.skippedOccurrence)
        XCTAssertEqual(r.h.engine.scheduled.count, 10)
        XCTAssertEqual(scheduledDates(r).first, tuesday7)
    }

    func testSkipNextOnAOneTimeAlarmDisablesItAndCancelsItsOccurrence() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(oneTimeDraft())
        XCTAssertEqual(r.h.engine.scheduled.count, 1)

        await r.library.skipNext(alarm)

        XCTAssertFalse(alarm.isEnabled)
        XCTAssertNil(alarm.skippedOccurrence)
        XCTAssertTrue(r.h.engine.scheduled.isEmpty)
        XCTAssertEqual(try r.alarms().count, 1)
    }

    func testSkipNextDoesNothingWhileASkipIsAlreadyPending() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        await r.library.skipNext(alarm)
        let cancelledBefore = r.h.engine.cancelledIDs.count

        await r.library.skipNext(alarm)

        XCTAssertEqual(alarm.skippedOccurrence, r.date(day: 22, hour: 7))
        XCTAssertEqual(r.h.engine.cancelledIDs.count, cancelledBefore)
        XCTAssertEqual(r.h.engine.scheduled.count, 9)
    }

    func testTheSkipIsClearedOnTheFirstResyncAfterItPasses() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        await r.library.skipNext(alarm)
        XCTAssertNotNil(alarm.skippedOccurrence)

        // Before the skipped time nothing is cleared.
        r.h.clock.now = r.date(day: 22, hour: 6, minute: 30)
        await r.h.scheduler.resyncAll(reason: .alarmEvent)
        XCTAssertEqual(alarm.skippedOccurrence, r.date(day: 22, hour: 7))

        // Once it has passed, the next resync clears it, and Wednesday onward is untouched.
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 1)
        await r.h.scheduler.resyncAll(reason: .alarmEvent)

        XCTAssertNil(alarm.skippedOccurrence)
        XCTAssertTrue(scheduledDates(r).contains(r.date(day: 23, hour: 7)))
        XCTAssertTrue(try r.records().isEmpty, "a skipped occurrence is not a wake")
    }

    func testClearExpiredSkipsClearsOnlySkipsThatHavePassed() async throws {
        let r = try RecorderHarness()
        let alarm = try r.h.insertAlarm()
        XCTAssertNil(r.library.lastSaveError)

        r.library.clearExpiredSkips()
        XCTAssertNil(alarm.skippedOccurrence)

        alarm.skippedOccurrence = r.date(day: 22, hour: 7)
        try r.h.context.save()
        r.h.clock.now = r.date(day: 22, hour: 8)
        r.library.clearExpiredSkips()
        XCTAssertNil(alarm.skippedOccurrence)

        // A skip still in the future stays.
        alarm.skippedOccurrence = r.date(day: 23, hour: 7)
        r.library.clearExpiredSkips()
        XCTAssertEqual(alarm.skippedOccurrence, r.date(day: 23, hour: 7))
    }

    // MARK: I'm Up (ACT-02, ACT-03, D-03)

    func testImUpInsideTheWindowCancelsThatOccurrenceAndStoresAnEarlyRecord() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        let tuesday7 = r.date(day: 22, hour: 7)
        let tenBefore = r.date(day: 22, hour: 6, minute: 50)
        r.h.clock.now = tenBefore

        let worked = await r.library.imUp(alarm, occurrence: tuesday7)

        XCTAssertTrue(worked)
        let records = try r.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.scheduledTime, tuesday7)
        XCTAssertEqual(records.first?.dismissedTime, tenBefore)
        XCTAssertEqual(records.first?.dismissedEarly, true)

        let dates = scheduledDates(r)
        XCTAssertFalse(dates.contains(tuesday7))
        XCTAssertTrue(dates.contains(r.date(day: 23, hour: 7)), "tomorrow's occurrence stays")
        XCTAssertTrue(alarm.isEnabled)

        // The occurrence passes without ringing: it is not recorded a second time.
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 5)
        await r.h.scheduler.resyncAll(reason: .alarmEvent)
        XCTAssertEqual(try r.records().count, 1)
    }

    func testImUpOutsideTheWindowReturnsFalseAndChangesNothing() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        let tuesday7 = r.date(day: 22, hour: 7)
        r.h.clock.now = r.date(day: 22, hour: 6, minute: 35)
        let before = r.h.store.load()

        let worked = await r.library.imUp(alarm, occurrence: tuesday7)

        XCTAssertFalse(worked)
        XCTAssertTrue(try r.records().isEmpty)
        XCTAssertTrue(r.h.engine.cancelledIDs.isEmpty)
        XCTAssertTrue(scheduledDates(r).contains(tuesday7))
        XCTAssertEqual(r.h.store.load(), before)
    }

    func testImUpIsNotAvailableAfterTheAlarmHasFired() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        let tuesday7 = r.date(day: 22, hour: 7)
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 1)

        let worked = await r.library.imUp(alarm, occurrence: tuesday7)

        XCTAssertFalse(worked)
        XCTAssertTrue(try r.records().isEmpty)
    }

    func testImUpUsesAThirtyMinuteWindowWhenSunriseIsOff() async throws {
        let r = try RecorderHarness()
        var draft = AlarmDraft.newAlarm()
        draft.sunrise.isEnabled = false
        let alarm = await r.library.create(draft)
        let tuesday7 = r.date(day: 22, hour: 7)

        r.h.clock.now = r.date(day: 22, hour: 6, minute: 25)
        let tooEarly = await r.library.imUp(alarm, occurrence: tuesday7)
        XCTAssertFalse(tooEarly)

        r.h.clock.now = r.date(day: 22, hour: 6, minute: 35)
        let inWindow = await r.library.imUp(alarm, occurrence: tuesday7)
        XCTAssertTrue(inWindow)
        XCTAssertFalse(scheduledDates(r).contains(tuesday7))
    }

    func testImUpKeepsTheWakeUpCheckForThatOccurrenceScheduled() async throws {
        let r = try RecorderHarness()
        r.h.scheduler.includeWakeUpChecks = true
        var draft = AlarmDraft.newAlarm()
        draft.wakeUpCheckEnabled = true
        draft.wakeUpCheckDelayMinutes = 5
        let alarm = await r.library.create(draft)

        let tuesday7 = r.date(day: 22, hour: 7)
        let checkTime = r.date(day: 22, hour: 7, minute: 5, second: 30)
        XCTAssertNotNil(r.entry(kind: .wakeUpCheck, at: checkTime))
        r.h.clock.now = r.date(day: 22, hour: 6, minute: 50)

        let worked = await r.library.imUp(alarm, occurrence: tuesday7)

        XCTAssertTrue(worked)
        XCTAssertNil(r.entry(kind: .primary, at: tuesday7))
        XCTAssertNotNil(r.entry(kind: .wakeUpCheck, at: checkTime), "the check is keyed to the original time")
        XCTAssertTrue(scheduledDates(r).contains(checkTime))
        XCTAssertNotNil(r.entry(kind: .primary, at: r.date(day: 23, hour: 7)))
    }

    func testImUpOnAOneTimeAlarmDisablesItAfterRecording() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(oneTimeDraft())
        let tuesday7 = r.date(day: 22, hour: 7)
        let tenBefore = r.date(day: 22, hour: 6, minute: 50)
        r.h.clock.now = tenBefore

        let worked = await r.library.imUp(alarm, occurrence: tuesday7)

        XCTAssertTrue(worked)
        XCTAssertFalse(alarm.isEnabled)
        XCTAssertEqual(try r.alarms().count, 1, "the row is kept")
        XCTAssertTrue(r.h.engine.scheduled.isEmpty)
        let record = try XCTUnwrap(try r.records().first)
        XCTAssertEqual(try r.records().count, 1)
        XCTAssertTrue(record.dismissedEarly)
        XCTAssertEqual(record.dismissedTime, tenBefore)
    }

    func testImUpTwiceKeepsASingleRecord() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        let tuesday7 = r.date(day: 22, hour: 7)
        r.h.clock.now = r.date(day: 22, hour: 6, minute: 50)

        let first = await r.library.imUp(alarm, occurrence: tuesday7)
        r.h.clock.now = r.date(day: 22, hour: 6, minute: 55)
        let second = await r.library.imUp(alarm, occurrence: tuesday7)

        XCTAssertTrue(first)
        XCTAssertTrue(second)
        XCTAssertEqual(try r.records().count, 1)
    }
}

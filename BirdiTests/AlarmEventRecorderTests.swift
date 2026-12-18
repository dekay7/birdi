import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// A scheduler, library and recorder wired together on the fake engine (ACT-03, SCHED-05).
@MainActor
struct RecorderHarness {
    let h: SchedulerHarness
    let library: AlarmLibrary
    let recorder: AlarmEventRecorder

    init(authorization: EngineAuthorization = .authorized) throws {
        let h = try SchedulerHarness(authorization: authorization)
        let library = AlarmLibrary(modelContext: h.context, scheduler: h.scheduler)
        let clock = h.clock
        let recorder = AlarmEventRecorder(modelContext: h.context, now: { clock.now })
        recorder.install(on: h.scheduler, library: library)
        self.h = h
        self.library = library
        self.recorder = recorder
    }

    /// Monday 2026-12-21 is the harness start day, so day 22 is Tuesday.
    func date(day: Int, hour: Int, minute: Int = 0, second: Int = 0) -> Date {
        h.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second))!
    }

    func records() throws -> [WakeRecord] {
        try h.context.fetch(FetchDescriptor<WakeRecord>())
    }

    func alarms() throws -> [WakeAlarm] {
        try h.context.fetch(FetchDescriptor<WakeAlarm>())
    }

    /// The store entry for one occurrence.
    func entry(kind: OccurrenceKind, at fireDate: Date) -> ScheduledOccurrence? {
        h.store.load().first { $0.occurrence.kind == kind && $0.occurrence.fireDate == fireDate }
    }

    /// Plays one alarm ringing: the system reports it alerting, the app notes it, then the user stops it
    /// and AlarmKit forgets it. The fake's `cancel` is how an alarm leaves the live set.
    func ring(_ entry: ScheduledOccurrence, watched: Bool) async {
        if watched {
            h.engine.setState(.alerting, for: entry.alarmKitID)
            recorder.noteLive(await h.engine.liveAlarms())
        }
        await h.engine.cancel(id: entry.alarmKitID)
    }
}

@MainActor
final class AlarmEventRecorderTests: XCTestCase {
    private func oneTimeDraft() -> AlarmDraft {
        var draft = AlarmDraft.newAlarm()
        draft.repeatDays = []
        return draft
    }

    // MARK: Tracer (ACT-03, SCHED-05)

    func testTracerARungOneTimeAlarmBecomesExactlyOneWakeRecordAndTurnsOff() async throws {
        let r = try RecorderHarness()
        try r.h.insertAlarm(oneTimeDraft())
        await r.h.scheduler.resyncAll(reason: .launch)

        let tuesday7 = r.date(day: 22, hour: 7)
        let primary = try XCTUnwrap(r.entry(kind: .primary, at: tuesday7))
        XCTAssertEqual(r.h.engine.scheduled.count, 1)

        // The alarm rings at 07:00 and the user stops it at 07:01.
        r.h.clock.now = tuesday7
        await r.ring(primary, watched: true)
        let stoppedAt = r.date(day: 22, hour: 7, minute: 1)
        r.h.clock.now = stoppedAt

        await r.h.scheduler.resyncAll(reason: .alarmEvent)

        let records = try r.records()
        XCTAssertEqual(records.count, 1)
        let record = try XCTUnwrap(records.first)
        XCTAssertEqual(record.scheduledTime, tuesday7)
        XCTAssertEqual(record.dismissedTime, stoppedAt)
        XCTAssertFalse(record.dismissedEarly)
        XCTAssertNil(record.wakeUpCheckPassed)

        // SCHED-05: the one-time alarm is off, and its row is kept.
        let alarm = try XCTUnwrap(try r.alarms().first)
        XCTAssertFalse(alarm.isEnabled)
        XCTAssertEqual(alarm.hour, 7)
        XCTAssertTrue(r.h.engine.scheduled.isEmpty)

        // AlarmKit replays the same state on every launch: still exactly one record.
        await r.h.scheduler.resyncAll(reason: .launch)
        await r.h.scheduler.resyncAll(reason: .foreground)
        XCTAssertEqual(try r.records().count, 1)
        XCTAssertEqual(try r.alarms().count, 1)
    }

    // MARK: Replays

    func testAReplayedStoreEntryDoesNotCreateASecondRecord() async throws {
        let r = try RecorderHarness()
        try r.h.insertAlarm(oneTimeDraft())
        await r.h.scheduler.resyncAll(reason: .launch)
        let tuesday7 = r.date(day: 22, hour: 7)
        let primary = try XCTUnwrap(r.entry(kind: .primary, at: tuesday7))
        let before = r.h.store.load()

        r.h.clock.now = tuesday7
        await r.ring(primary, watched: true)
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 1)
        await r.h.scheduler.resyncAll(reason: .alarmEvent)
        XCTAssertEqual(try r.records().count, 1)

        // Put the old store back, as if the per-device store lagged behind: the entry is still gone from
        // AlarmKit and still past, so reconcile reports it again, but the record already exists.
        r.h.store.save(before)
        await r.h.scheduler.resyncAll(reason: .launch)
        XCTAssertEqual(try r.records().count, 1)
    }

    func testARungRepeatingOccurrenceIsRecordedOnceAndTheAlarmStaysOn() async throws {
        let r = try RecorderHarness()
        try r.h.insertAlarm()
        await r.h.scheduler.resyncAll(reason: .launch)

        let tuesday7 = r.date(day: 22, hour: 7)
        let primary = try XCTUnwrap(r.entry(kind: .primary, at: tuesday7))
        r.h.clock.now = tuesday7
        await r.ring(primary, watched: true)
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 2)

        await r.h.scheduler.resyncAll(reason: .alarmEvent)
        await r.h.scheduler.resyncAll(reason: .launch)

        let records = try r.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.scheduledTime, tuesday7)
        XCTAssertEqual(records.first?.dismissedTime, r.date(day: 22, hour: 7, minute: 2))
        let alarm = try XCTUnwrap(try r.alarms().first)
        XCTAssertTrue(alarm.isEnabled)
        // Wednesday and later are still scheduled.
        XCTAssertNotNil(r.entry(kind: .primary, at: r.date(day: 23, hour: 7)))
    }

    func testARungAlarmTheAppNeverSawAlertingGetsItsFireTimeAsDismissedTime() async throws {
        let r = try RecorderHarness()
        try r.h.insertAlarm()
        await r.h.scheduler.resyncAll(reason: .launch)

        let tuesday7 = r.date(day: 22, hour: 7)
        let primary = try XCTUnwrap(r.entry(kind: .primary, at: tuesday7))
        await r.ring(primary, watched: false)
        // The app was not running; it only wakes up at 09:30.
        r.h.clock.now = r.date(day: 22, hour: 9, minute: 30)

        await r.h.scheduler.resyncAll(reason: .launch)

        let record = try XCTUnwrap(try r.records().first)
        XCTAssertEqual(try r.records().count, 1)
        XCTAssertEqual(record.scheduledTime, tuesday7)
        XCTAssertEqual(record.dismissedTime, tuesday7)
    }

    func testAnAlarmThatIsStillAlertingIsNotRecordedYet() async throws {
        let r = try RecorderHarness()
        try r.h.insertAlarm(oneTimeDraft())
        await r.h.scheduler.resyncAll(reason: .launch)

        let tuesday7 = r.date(day: 22, hour: 7)
        let primary = try XCTUnwrap(r.entry(kind: .primary, at: tuesday7))
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 1)
        r.h.engine.setState(.alerting, for: primary.alarmKitID)
        r.recorder.noteLive(await r.h.engine.liveAlarms())

        await r.h.scheduler.resyncAll(reason: .alarmEvent)

        XCTAssertTrue(try r.records().isEmpty)
        // A ringing one-time alarm is switched off at once (SCHED-05), but it keeps ringing.
        XCTAssertFalse(try XCTUnwrap(try r.alarms().first).isEnabled)
        XCTAssertNotNil(r.h.engine.scheduled[primary.alarmKitID])
    }

    // MARK: Wake-Up Check (CHK-02)

    func testAnUnansweredWakeUpCheckMarksTheRecordFailedAndIsNeverRescheduled() async throws {
        let r = try RecorderHarness()
        r.h.scheduler.includeWakeUpChecks = true
        var draft = oneTimeDraft()
        draft.wakeUpCheckEnabled = true
        draft.wakeUpCheckDelayMinutes = 5
        try r.h.insertAlarm(draft)
        await r.h.scheduler.resyncAll(reason: .launch)

        let tuesday7 = r.date(day: 22, hour: 7)
        let primary = try XCTUnwrap(r.entry(kind: .primary, at: tuesday7))
        let check = try XCTUnwrap(r.entry(kind: .wakeUpCheck, at: r.date(day: 22, hour: 7, minute: 5, second: 30)))

        r.h.clock.now = tuesday7
        await r.ring(primary, watched: true)
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 1)
        await r.h.scheduler.resyncAll(reason: .alarmEvent)
        XCTAssertEqual(try r.records().count, 1)
        XCTAssertNil(try r.records().first?.wakeUpCheckPassed)
        // The check alarm survives the resync that follows the ring, so it can still ring.
        XCTAssertNotNil(r.entry(kind: .wakeUpCheck, at: check.occurrence.fireDate))
        XCTAssertNotNil(r.h.engine.scheduled[check.alarmKitID])

        // The check alarm rings and nobody answers.
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 5, second: 30)
        await r.ring(check, watched: true)
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 7)
        await r.h.scheduler.resyncAll(reason: .alarmEvent)

        var records = try r.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.scheduledTime, tuesday7)
        XCTAssertEqual(records.first?.wakeUpCheckPassed, false)

        // Replays change nothing, and the resolved check is not scheduled again.
        await r.h.scheduler.resyncAll(reason: .launch)
        records = try r.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.wakeUpCheckPassed, false)
        XCTAssertNil(r.entry(kind: .wakeUpCheck, at: r.date(day: 22, hour: 7, minute: 5, second: 30)))
    }

    func testHandlingAnUnansweredCheckNeverOverwritesAnAnswerThatIsAlreadyStored() async throws {
        let r = try RecorderHarness()
        let alarmID = UUID()
        let tuesday7 = r.date(day: 22, hour: 7)
        let row = WakeRecord(alarmID: alarmID, scheduledTime: tuesday7, dismissedTime: tuesday7)
        row.wakeUpCheckPassed = true
        r.h.context.insert(row)
        try r.h.context.save()

        let checkEntry = ScheduledOccurrence(
            alarmKitID: UUID(),
            occurrence: Occurrence(
                alarmID: alarmID,
                fireDate: r.date(day: 22, hour: 7, minute: 5, second: 30),
                kind: .wakeUpCheck,
                originalFireDate: tuesday7
            )
        )
        let result = ReconcileResult(
            future: [], protected: [], dismissed: [], unansweredWakeUpChecks: [checkEntry],
            vanished: [], oneTimeAlarmIDsToDisable: []
        )

        await r.recorder.handle(result)
        await r.recorder.handle(result)

        let records = try r.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.wakeUpCheckPassed, true)
    }

    // MARK: Hooks the scheduler reads

    func testHandledOccurrencesAndRecordedPrimariesUseTheirLookbackWindows() async throws {
        let r = try RecorderHarness()
        let alarmID = UUID()
        let now = r.h.clock.now
        func insert(daysFromNow: Double, early: Bool = false, passed: Bool? = nil) -> OccurrenceRef {
            let time = now.addingTimeInterval(daysFromNow * 86_400)
            let row = WakeRecord(alarmID: alarmID, scheduledTime: time, dismissedTime: time, dismissedEarly: early)
            row.wakeUpCheckPassed = passed
            r.h.context.insert(row)
            return row.occurrenceRef
        }
        let futureEarly = insert(daysFromNow: 0.3, early: true)
        let recentEarly = insert(daysFromNow: -1, early: true)
        let oldEarly = insert(daysFromNow: -3, early: true)
        let recentAnswered = insert(daysFromNow: -1.5, passed: false)
        let recentPlain = insert(daysFromNow: -1)
        let tenDaysOld = insert(daysFromNow: -10)
        let twentyDaysOld = insert(daysFromNow: -20)
        try r.h.context.save()

        let handled = r.recorder.handledOccurrences()
        XCTAssertEqual(handled.dismissedEarly, [futureEarly, recentEarly])
        XCTAssertFalse(handled.dismissedEarly.contains(oldEarly))
        XCTAssertEqual(handled.resolvedWakeUpChecks, [recentAnswered])

        let recorded = r.recorder.recordedPrimaries()
        XCTAssertTrue(recorded.isSuperset(of: [futureEarly, recentEarly, oldEarly, recentAnswered, recentPlain, tenDaysOld]))
        XCTAssertFalse(recorded.contains(twentyDaysOld))
    }

    func testTheLiveObserverHearsEveryUpdateBeforeTheResync() async throws {
        let r = try RecorderHarness()
        try r.h.insertAlarm(oneTimeDraft())
        await r.h.scheduler.resyncAll(reason: .launch)
        r.h.scheduler.liveAlarmDebounce = .milliseconds(10)
        let primary = try XCTUnwrap(r.entry(kind: .primary, at: r.date(day: 22, hour: 7)))

        var heard: [[LiveAlarm]] = []
        let installed = r.h.scheduler.liveObserver
        r.h.scheduler.liveObserver = { live in
            heard.append(live)
            installed?(live)
        }
        r.h.scheduler.startObserving()
        defer { r.h.scheduler.stopObserving() }
        await Task.yield()

        r.h.engine.setState(.alerting, for: primary.alarmKitID)
        await r.h.engine.emitLiveAlarms()
        for _ in 0..<20 where heard.isEmpty { try await Task.sleep(for: .milliseconds(25)) }

        XCTAssertEqual(heard.first?.first?.state, .alerting)
    }
}

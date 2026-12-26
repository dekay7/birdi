import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// A resync pass must never act on data it cannot trust (CR-01, WR-02, SCHED-02, SCHED-03, SCHED-06,
/// SCHED-07). A store that did not open, a saved-alarm read that threw and an AlarmKit read that threw all
/// end the pass with nothing cancelled, scheduled, swept or saved, and say why through `scheduler.pause`.
///
/// The fake engine is the spy: `cancelledIDs`, `scheduleCallCount` and `scheduled` show what a pass did.
/// Monday 2026-12-21 12:00 in New York, so the default alarm (7:00 AM, Monday to Friday) has exactly ten
/// occurrences in the 14 day window.
@MainActor
final class ResyncSafetyTests: XCTestCase {
    private struct TestOpenFailure: Error {}

    /// Two launches of the app over one engine and one set of defaults, like two runs of the real app on
    /// one phone: AlarmKit and the per-device store outlive the process, the in-memory model store does not.
    @MainActor
    private struct LaunchRig {
        let engine = FakeAlarmEngine(authorization: .authorized)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let calendar: Calendar
        let start: Date

        init() {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "America/New_York")!
            self.calendar = calendar
            self.start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        }

        /// One launch. With `storeOpens` false the container factory throws for the on-disk request and
        /// returns an empty in-memory container for the fallback, which is what `AppServices.make` sees when
        /// the real store cannot be opened.
        func launch(storeOpens: Bool) -> AppServices {
            let start = self.start
            let calendar = self.calendar
            return AppServices.make(
                engine: engine,
                inMemory: false,
                defaults: defaults,
                isPad: false,
                makeContainer: { inMemory in
                    if !inMemory && !storeOpens { throw TestOpenFailure() }
                    return try BirdiModelContainer.make(inMemory: true)
                },
                now: { start },
                calendar: { calendar }
            )
        }

        /// A healthy first launch that creates the default alarm: ten alarms live in the engine and ten
        /// entries sit in the per-device store. Then one more live alarm that Birdi has no record of.
        func healthyLaunchThenAnOrphan() async -> (entries: [ScheduledOccurrence], orphan: UUID) {
            let first = launch(storeOpens: true)
            await first.library.create(AlarmDraft.newAlarm())
            let orphan = UUID()
            engine.insertUntracked(id: orphan, fireDate: start.addingTimeInterval(3 * 24 * 3600))
            return (first.scheduler.scheduledEntries(), orphan)
        }
    }

    // MARK: Store gate (CR-01)

    func testAFailedStoreOpenPausesSchedulingBeforeAnyPassHasRun() async throws {
        let rig = LaunchRig()
        _ = await rig.healthyLaunchThenAnOrphan()

        let second = rig.launch(storeOpens: false)

        XCTAssertNotNil(second.storageProblem)
        XCTAssertEqual(second.scheduler.pause, .storageUnavailable)
        XCTAssertEqual(second.scheduler.passCount, 0)
    }

    func testTracerAPassOnAStoreThatFailedToOpenCancelsAndSchedulesNothing() async throws {
        let rig = LaunchRig()
        let (entriesBefore, orphan) = await rig.healthyLaunchThenAnOrphan()
        XCTAssertEqual(rig.engine.scheduled.count, 11)
        XCTAssertEqual(entriesBefore.count, 10)
        let liveBefore = Set(rig.engine.scheduled.keys)
        let callsBefore = rig.engine.scheduleCallCount

        let second = rig.launch(storeOpens: false)
        await second.scheduler.resyncAll(reason: .launch)

        XCTAssertTrue(rig.engine.cancelledIDs.isEmpty, "a paused pass cancels nothing")
        XCTAssertEqual(rig.engine.scheduleCallCount, callsBefore)
        XCTAssertEqual(Set(rig.engine.scheduled.keys), liveBefore)
        XCTAssertNotNil(rig.engine.scheduled[orphan], "the orphan sweep is paused too")
        XCTAssertEqual(second.scheduler.scheduledEntries(), entriesBefore)
        XCTAssertNil(second.scheduler.lastResync)
        XCTAssertEqual(second.scheduler.passCount, 1)
        XCTAssertEqual(second.scheduler.pause, .storageUnavailable)
    }

    func testNegativeControlTheSamePassOnAnEmptyHealthyStoreCancelsEverything() async throws {
        let rig = LaunchRig()
        let (entriesBefore, orphan) = await rig.healthyLaunchThenAnOrphan()

        // The second launch's store opens fine and is empty, as the broken fallback is.
        let second = rig.launch(storeOpens: true)
        XCTAssertNil(second.scheduler.pause)
        await second.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(rig.engine.cancelledIDs.count, 11)
        XCTAssertEqual(Set(rig.engine.cancelledIDs), Set(entriesBefore.map(\.alarmKitID)).union([orphan]))
        XCTAssertTrue(rig.engine.scheduled.isEmpty)
        XCTAssertTrue(second.scheduler.scheduledEntries().isEmpty)
    }

    func testAnAlarmThatIsNotTrackedSurvivesAPausedPass() async throws {
        let rig = LaunchRig()
        let (_, orphan) = await rig.healthyLaunchThenAnOrphan()

        let second = rig.launch(storeOpens: false)
        await second.scheduler.resyncAll(reason: .launch)
        await second.scheduler.resyncAll(reason: .foreground)

        XCTAssertNotNil(rig.engine.scheduled[orphan])
        XCTAssertFalse(rig.engine.cancelledIDs.contains(orphan))
    }

    func testCreatingAnAlarmOnAStoreThatFailedToOpenSchedulesAndCancelsNothing() async throws {
        let rig = LaunchRig()
        let (entriesBefore, _) = await rig.healthyLaunchThenAnOrphan()
        let liveBefore = Set(rig.engine.scheduled.keys)
        let callsBefore = rig.engine.scheduleCallCount

        let second = rig.launch(storeOpens: false)
        await second.library.create(AlarmDraft.newAlarm())

        XCTAssertEqual(rig.engine.scheduleCallCount, callsBefore)
        XCTAssertTrue(rig.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(Set(rig.engine.scheduled.keys), liveBefore)
        XCTAssertEqual(second.scheduler.scheduledEntries(), entriesBefore)
    }

    func testTurningRingAlarmsOffOnAStoreThatFailedToOpenCancelsNothing() async throws {
        let rig = LaunchRig()
        let (entriesBefore, _) = await rig.healthyLaunchThenAnOrphan()
        let liveBefore = Set(rig.engine.scheduled.keys)

        let second = rig.launch(storeOpens: false)
        second.settings.ringAlarmsOnThisDevice = false
        await second.scheduler.resyncAll(reason: .settingsChange)

        XCTAssertTrue(rig.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(Set(rig.engine.scheduled.keys), liveBefore)
        XCTAssertEqual(second.scheduler.scheduledEntries(), entriesBefore)
        XCTAssertEqual(second.scheduler.pause, .storageUnavailable)
    }

    func testAHealthyLaunchHasNoPause() async throws {
        let rig = LaunchRig()
        let services = rig.launch(storeOpens: true)

        XCTAssertNil(services.storageProblem)
        XCTAssertNil(services.scheduler.pause)
        await services.scheduler.resyncAll(reason: .launch)
        XCTAssertNil(services.scheduler.pause)
    }

    // MARK: Saved-alarm read gate (CR-01)

    /// Counts how often a reader ran, so a test can let the first read work and fail the second.
    @MainActor
    private final class ReadCounter {
        var count = 0
    }

    func testAFailedSavedAlarmReadPausesThePassAndChangesNothing() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        let storeBefore = h.store.load()
        let liveBefore = Set(h.engine.scheduled.keys)
        let callsBefore = h.engine.scheduleCallCount
        let resyncedBefore = h.scheduler.lastResync
        let issueBefore = h.scheduler.lastIssue
        XCTAssertEqual(storeBefore.count, 10)

        // A day later a healthy pass would plan something new, so the unchanged calls below are the gate.
        h.clock.now = h.clock.now.addingTimeInterval(24 * 3600)
        h.scheduler.readAlarms = { throw TestOpenFailure() }
        await h.scheduler.resyncAll(reason: .foreground)

        XCTAssertTrue(h.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(h.engine.scheduleCallCount, callsBefore)
        XCTAssertEqual(Set(h.engine.scheduled.keys), liveBefore)
        XCTAssertEqual(h.store.load(), storeBefore)
        XCTAssertEqual(h.scheduler.pause, .fetchFailed)
        XCTAssertEqual(h.scheduler.lastResync, resyncedBefore)
        XCTAssertEqual(h.scheduler.lastIssue, issueBefore)
    }

    func testTheNextGoodReadRecoversWithoutDuplicatesOrLosses() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        let liveBefore = Set(h.engine.scheduled.keys)
        let callsBefore = h.engine.scheduleCallCount
        let storeBefore = h.store.load()

        let working = h.scheduler.readAlarms
        h.scheduler.readAlarms = { throw TestOpenFailure() }
        await h.scheduler.resyncAll(reason: .foreground)
        XCTAssertEqual(h.scheduler.pause, .fetchFailed)

        h.scheduler.readAlarms = working
        await h.scheduler.resyncAll(reason: .foreground)

        XCTAssertNil(h.scheduler.pause)
        XCTAssertEqual(Set(h.engine.scheduled.keys), liveBefore)
        XCTAssertEqual(h.engine.scheduleCallCount, callsBefore)
        XCTAssertTrue(h.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(h.store.load(), storeBefore)
    }

    func testAFailedSecondReadAfterTheDismissalHandlerAlsoPausesThePass() async throws {
        let rig = LaunchRig()
        let services = rig.launch(storeOpens: true)
        await services.library.create(AlarmDraft.newAlarm())
        let liveBefore = Set(rig.engine.scheduled.keys)
        let callsBefore = rig.engine.scheduleCallCount
        let storeBefore = services.scheduler.scheduledEntries()
        XCTAssertEqual(liveBefore.count, 10)

        // The first read of the pass works and the second one throws. Read as "no alarms", that second read
        // would cancel every entry.
        let counter = ReadCounter()
        let working = services.scheduler.readAlarms
        services.scheduler.readAlarms = {
            counter.count += 1
            if counter.count > 1 { throw TestOpenFailure() }
            return try working()
        }
        await services.scheduler.resyncAll(reason: .foreground)

        XCTAssertEqual(counter.count, 2, "the pass reached its second read")
        XCTAssertTrue(rig.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(rig.engine.scheduleCallCount, callsBefore)
        XCTAssertEqual(Set(rig.engine.scheduled.keys), liveBefore)
        XCTAssertEqual(services.scheduler.scheduledEntries(), storeBefore)
        XCTAssertEqual(services.scheduler.pause, .fetchFailed)
    }

    func testAFailedReadOnAFreshLaunchSchedulesNothing() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        h.scheduler.readAlarms = { throw TestOpenFailure() }

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduleCallCount, 0)
        XCTAssertTrue(h.engine.scheduled.isEmpty)
        XCTAssertTrue(h.store.load().isEmpty)
        XCTAssertEqual(h.scheduler.pause, .fetchFailed)
    }

    // MARK: AlarmKit read gate (WR-02)

    private func oneTimeDraft() -> AlarmDraft {
        var draft = AlarmDraft.newAlarm()
        draft.repeatDays = []
        return draft
    }

    /// A one-time 7:00 alarm and a weekday 9:00 alarm are scheduled, then the one-time alarm rings and is
    /// dismissed while Birdi is not watching: it is gone from AlarmKit and past, with no wake record.
    private func stageADismissedOneTimeAlarm() async throws -> (r: RecorderHarness, primary: ScheduledOccurrence) {
        let r = try RecorderHarness()
        let oneTime = try r.h.insertAlarm(oneTimeDraft())
        var weekdays = AlarmDraft.newAlarm()
        weekdays.hour = 9
        try r.h.insertAlarm(weekdays)
        await r.h.scheduler.resyncAll(reason: .launch)
        let entries = r.h.store.load()
        XCTAssertEqual(entries.count, 11)
        let primary = try XCTUnwrap(
            entries.first { $0.occurrence.alarmID == oneTime.id && $0.occurrence.kind == .primary }
        )
        r.h.clock.now = r.date(day: 22, hour: 7, minute: 1)
        await r.h.engine.cancel(id: primary.alarmKitID)
        return (r, primary)
    }

    func testAFailedAlarmKitReadPausesThePassBeforeAnyWakeRecordOrReschedule() async throws {
        let (r, _) = try await stageADismissedOneTimeAlarm()
        let cancelledBefore = r.h.engine.cancelledIDs
        let callsBefore = r.h.engine.scheduleCallCount
        let storeBefore = r.h.store.load()

        r.h.engine.liveReadFailure = .other("AlarmKit read failed")
        await r.h.scheduler.resyncAll(reason: .alarmEvent)

        XCTAssertEqual(r.h.engine.cancelledIDs, cancelledBefore)
        XCTAssertEqual(r.h.engine.scheduleCallCount, callsBefore)
        XCTAssertEqual(r.h.store.load(), storeBefore)
        XCTAssertTrue(try r.records().isEmpty, "no false wake record")
        XCTAssertEqual(try r.alarms().filter(\.isEnabled).count, 2, "the one-time alarm is not switched off")
        XCTAssertEqual(r.h.scheduler.pause, .alarmKitReadFailed)
    }

    func testTheNextGoodAlarmKitReadRecoversWithoutSchedulingAnythingTwice() async throws {
        let (r, primary) = try await stageADismissedOneTimeAlarm()
        let futureIDs = Set(r.h.store.load().map(\.alarmKitID)).subtracting([primary.alarmKitID])
        let callsBefore = r.h.engine.scheduleCallCount

        r.h.engine.liveReadFailure = .other("AlarmKit read failed")
        await r.h.scheduler.resyncAll(reason: .alarmEvent)
        XCTAssertEqual(r.h.scheduler.pause, .alarmKitReadFailed)

        r.h.engine.liveReadFailure = nil
        await r.h.scheduler.resyncAll(reason: .alarmEvent)

        XCTAssertNil(r.h.scheduler.pause)
        XCTAssertEqual(r.h.engine.scheduleCallCount, callsBefore)
        XCTAssertTrue(futureIDs.isSubset(of: Set(r.h.engine.scheduled.keys)))
        let fireDates = r.h.engine.scheduled.values.map(\.fireDate)
        XCTAssertEqual(Set(fireDates).count, fireDates.count, "no occurrence is live twice")
        XCTAssertEqual(try r.records().count, 1, "the dismissal is recorded once, by the first good read")
    }

    func testAnAlarmKitListThatIsReadAndEmptyIsStillTreatedAsEmpty() async throws {
        let (r, _) = try await stageADismissedOneTimeAlarm()
        // AlarmKit really holds nothing: every remaining alarm is gone, and the read works.
        for entry in r.h.store.load() { await r.h.engine.cancel(id: entry.alarmKitID) }
        let callsBefore = r.h.engine.scheduleCallCount

        await r.h.scheduler.resyncAll(reason: .alarmEvent)

        XCTAssertNil(r.h.scheduler.pause)
        XCTAssertEqual(try r.records().count, 1, "the due primary is recorded as dismissed")
        XCTAssertEqual(r.h.engine.scheduleCallCount, callsBefore + 10, "the vanished weekday alarms are scheduled again")
        XCTAssertEqual(r.h.engine.scheduled.count, 10)
    }

    func testRingAlarmsOffWithAFailedAlarmKitReadCancelsNothingUntilTheReadWorks() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        let storeBefore = h.store.load()
        let liveBefore = Set(h.engine.scheduled.keys)

        h.settings.ringAlarmsOnThisDevice = false
        h.engine.liveReadFailure = .other("AlarmKit read failed")
        await h.scheduler.resyncAll(reason: .settingsChange)

        XCTAssertTrue(h.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(h.store.load(), storeBefore)
        XCTAssertEqual(Set(h.engine.scheduled.keys), liveBefore)
        XCTAssertEqual(h.scheduler.pause, .alarmKitReadFailed)

        h.engine.liveReadFailure = nil
        await h.scheduler.resyncAll(reason: .settingsChange)

        XCTAssertNil(h.scheduler.pause)
        XCTAssertEqual(Set(h.engine.cancelledIDs), Set(storeBefore.map(\.alarmKitID)))
        XCTAssertTrue(h.store.load().isEmpty)
        XCTAssertTrue(h.engine.scheduled.isEmpty)
    }

    func testTheNonThrowingLiveAlarmsConvenienceAndTheStreamHelperSurviveAFailureSetting() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        let stream = h.engine.liveAlarmChanges()

        let live = await h.engine.liveAlarms()
        XCTAssertEqual(live.count, 10)

        h.engine.liveReadFailure = .other("AlarmKit read failed")
        let failed = await h.engine.liveAlarms()
        XCTAssertTrue(failed.isEmpty)

        await h.engine.emitLiveAlarms()
        var iterator = stream.makeAsyncIterator()
        let published = await iterator.next()
        XCTAssertEqual(published?.count, 10, "emitLiveAlarms still publishes the live set")
    }

    // MARK: Challenge record gate (HS-09)

    func testUnreadableChallengeRecordsCancelNoBackup() async throws {
        let c = try ChainHarness()
        try c.alarm()
        try c.alarm(daily: true, hour: 9)
        await c.resync()
        c.h.clock.now = c.t(3, 30)
        await c.ringDue()
        await c.resync()
        let backups = Set(c.entries(.backup).map(\.alarmKitID))
        XCTAssertFalse(backups.isEmpty)
        c.h.defaults.set(Data("x".utf8), forKey: "birdi.challengeSessions.v1")
        try c.alarm(heavy: false, hour: 11)

        await c.resync()

        XCTAssertTrue(backups.isDisjoint(with: c.engine.cancelledIDs))
        XCTAssertEqual(c.count(at: c.t(240)), 1)
        XCTAssertNotNil(c.h.scheduler.lastIssue)
        XCTAssertNotNil(try c.session(), "the ringing alarm has its record again")
        XCTAssertNotNil(try c.session(c.t(120)))
        await c.resync()
        XCTAssertTrue(backups.isDisjoint(with: c.engine.cancelledIDs))
        XCTAssertNil(c.h.scheduler.lastIssue)
    }

    // MARK: Home banner mapping (SCHED-07)

    func testTheBannerPutsAStorageFailureFirstEvenWhenPermissionIsDenied() async throws {
        let rig = LaunchRig()
        rig.engine.authorization = .denied
        let services = rig.launch(storeOpens: false)

        XCTAssertEqual(services.scheduler.authorization, .denied)
        XCTAssertEqual(ScheduleStatusBanner.status(services: services), .paused(.storageUnavailable))
    }

    func testTheBannerKeepsTheOlderStatusesInTheirOrder() async throws {
        let healthy = LaunchRig().launch(storeOpens: true)
        XCTAssertNil(ScheduleStatusBanner.status(services: healthy))

        let deniedRig = LaunchRig()
        deniedRig.engine.authorization = .denied
        let denied = deniedRig.launch(storeOpens: true)
        XCTAssertEqual(ScheduleStatusBanner.status(services: denied), .denied)

        let ringOff = LaunchRig().launch(storeOpens: true)
        ringOff.settings.ringAlarmsOnThisDevice = false
        XCTAssertEqual(ScheduleStatusBanner.status(services: ringOff), .ringOff)

        let limitRig = LaunchRig()
        limitRig.engine.limit = 3
        let limited = limitRig.launch(storeOpens: true)
        await limited.library.create(AlarmDraft.newAlarm())
        XCTAssertEqual(ScheduleStatusBanner.status(services: limited), .limitReached)

        let failingRig = LaunchRig()
        failingRig.engine.scheduleFailure = .other("refused")
        let failing = failingRig.launch(storeOpens: true)
        await failing.library.create(AlarmDraft.newAlarm())
        XCTAssertEqual(ScheduleStatusBanner.status(services: failing), .schedulingError)
    }

    func testTheBannerClearsOnceAGoodPassFollowsAFailedAlarmKitRead() async throws {
        let rig = LaunchRig()
        let services = rig.launch(storeOpens: true)
        await services.library.create(AlarmDraft.newAlarm())

        rig.engine.liveReadFailure = .other("AlarmKit read failed")
        await services.scheduler.resyncAll(reason: .foreground)
        XCTAssertEqual(ScheduleStatusBanner.status(services: services), .paused(.alarmKitReadFailed))

        rig.engine.liveReadFailure = nil
        await services.scheduler.resyncAll(reason: .foreground)
        XCTAssertNil(ScheduleStatusBanner.status(services: services))
    }
}

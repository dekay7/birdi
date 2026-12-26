import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// The recorder harness with the challenge records switched on. The clock starts Monday 2026-12-21 12:00, so
/// a 7:00 alarm rings first on Tuesday the 22nd.
@MainActor
struct ChainHarness {
    let r: RecorderHarness
    let records: ChallengeSessionStore

    init() throws {
        let r = try RecorderHarness()
        let records = ChallengeSessionStore(defaults: r.h.defaults)
        r.h.scheduler.challengeSessions = records
        self.r = r
        self.records = records
    }

    var h: SchedulerHarness { r.h }
    var engine: FakeAlarmEngine { r.h.engine }

    /// Tuesday's alarm time, or `minute` and `second` after it.
    func t(_ minute: Int = 0, _ second: Double = 0) -> Date {
        r.date(day: 22, hour: 7).addingTimeInterval(Double(minute) * 60 + second)
    }

    func draft(heavy: Bool = true, daily: Bool = false, check: Bool = false, hour: Int = 7) -> AlarmDraft {
        var draft = AlarmDraft.newAlarm()
        draft.label = "Up"
        draft.hour = hour
        draft.repeatDays = daily ? Array(1...7) : []
        draft.heavySleeper.isEnabled = heavy
        draft.wakeUpCheckEnabled = check
        if check { r.h.scheduler.includeWakeUpChecks = true }
        return draft
    }

    @discardableResult
    func alarm(heavy: Bool = true, daily: Bool = false, check: Bool = false, hour: Int = 7) throws -> WakeAlarm {
        try r.h.insertAlarm(draft(heavy: heavy, daily: daily, check: check, hour: hour))
    }

    func edit(_ alarm: WakeAlarm, _ change: (inout AlarmDraft) -> Void) throws {
        var draft = alarm.draft
        change(&draft)
        alarm.apply(draft)
        try r.h.context.save()
    }

    func resync() async {
        await r.h.scheduler.resyncAll(reason: .foreground)
    }

    func entries(_ kind: OccurrenceKind) -> [ScheduledOccurrence] {
        r.h.store.load().filter { $0.occurrence.kind == kind }
    }

    /// When the alarms of one kind that the engine really holds ring, soonest first.
    func live(_ kind: OccurrenceKind) -> [Date] {
        entries(kind).filter { engine.scheduled[$0.alarmKitID] != nil }.map(\.occurrence.fireDate).sorted()
    }

    func ahead(_ kind: OccurrenceKind) -> [Date] {
        live(kind).filter { $0 > r.h.clock.now }
    }

    /// Every alarm the engine holds for one minute.
    func count(at date: Date) -> Int {
        engine.scheduled.values.filter { $0.fireDate == date }.count
    }

    /// The alarms due by now rang and were stopped, so AlarmKit forgot them.
    func ringDue() async {
        for entry in r.h.store.load() where entry.occurrence.fireDate <= r.h.clock.now {
            await engine.cancel(id: entry.alarmKitID)
        }
    }

    func sessions() throws -> [ChallengeSession] {
        try records.load()
    }

    func session(_ day: Date? = nil) throws -> ChallengeSession? {
        let time = day ?? t()
        return try records.load().first { $0.alarmTime == time }
    }

    func isActive(at date: Date) throws -> Bool {
        ChallengeSessions.active(try sessions(), now: date, showing: nil) != nil
    }

    /// Finishes the challenge of `session` at the clock's time.
    func complete() throws {
        let ref = try XCTUnwrap(try session()).ref
        let now = r.h.clock.now
        records.update(ref) { $0.complete(now: now) }
    }
}

@MainActor
final class BackupChainSchedulerTests: XCTestCase {
    // MARK: The chain and the record (HS-09)

    func testAHeavySleeperAlarmGetsTwentyNineBackups() async throws {
        let c = try ChainHarness()
        let alarm = try c.alarm()

        await c.resync()

        XCTAssertEqual(c.engine.scheduled.count, 30)
        XCTAssertEqual(c.live(.primary), [c.t()])
        XCTAssertEqual(c.live(.backup), (1...29).map { c.t($0) })
        for entry in c.entries(.backup) {
            let request = try XCTUnwrap(c.engine.scheduled[entry.alarmKitID])
            XCTAssertEqual(request.title, "Up")
            XCTAssertEqual(request.toneFileName, "crisp_chime.caf")
            XCTAssertEqual(request.metadata.sunriseTime, c.t(-20))
            XCTAssertTrue(request.metadata.hasChallenge)
        }
        let sessions = try c.sessions()
        XCTAssertEqual(sessions.map(\.ref), [OccurrenceRef(alarmID: alarm.id, originalFireDate: c.t())])
        XCTAssertTrue(PhotoObjectCatalog.defaultIDs.contains(sessions.first?.photoObjectID ?? ""))
        XCTAssertTrue(c.h.store.load().allSatisfy(\.wasScheduledWithChallenge))
    }

    func testOnlyTheCheckOfAHeavySleeperAlarmCarriesTheChallenge() async throws {
        let c = try ChainHarness()
        let heavy = try c.alarm(check: true)
        try c.alarm(heavy: false, check: true, hour: 9)

        await c.resync()

        let checks = c.entries(.wakeUpCheck)
        XCTAssertEqual(checks.count, 2)
        for entry in checks {
            XCTAssertEqual(
                c.engine.scheduled[entry.alarmKitID]?.metadata.hasChallenge, entry.occurrence.alarmID == heavy.id)
        }
    }

    func testADailyAlarmHasChainsForThreeDaysAndARecordForEveryOccurrence() async throws {
        let c = try ChainHarness()
        try c.alarm(daily: true)

        await c.resync()

        let primaries = c.entries(.primary)
        XCTAssertGreaterThan(primaries.count, 3)
        XCTAssertEqual(c.entries(.backup).count, 87)
        XCTAssertEqual(Set(c.entries(.backup).map(\.occurrence.originalFireDate)), [c.t(), c.t(1440), c.t(2880)])
        XCTAssertEqual(try c.sessions().map(\.alarmTime), primaries.map(\.occurrence.fireDate))
    }

    func testWithoutRecordsOrHeavySleeperTheRequestsAreUnchanged() async throws {
        let off = try ChainHarness()
        off.h.scheduler.challengeSessions = nil
        try off.alarm(daily: true, check: true)
        await off.resync()
        XCTAssertTrue(off.entries(.backup).isEmpty)
        XCTAssertTrue(try off.sessions().isEmpty)
        XCTAssertTrue(off.entries(.wakeUpCheck).allSatisfy {
            off.engine.scheduled[$0.alarmKitID]?.metadata.hasChallenge == false
        })

        let ordinary = try ChainHarness()
        try ordinary.alarm(heavy: false, daily: true)
        await ordinary.resync()
        XCTAssertTrue(ordinary.entries(.backup).isEmpty)
        XCTAssertTrue(try ordinary.sessions().isEmpty)
        XCTAssertEqual(ordinary.engine.scheduled.count, ordinary.entries(.primary).count)
    }

    // MARK: The limit

    func testBackupsNeverTakeThePlaceOfAnOrdinaryAlarm() async throws {
        let unlimited = try ChainHarness()
        try unlimited.alarm(daily: true)
        try unlimited.alarm(heavy: false, daily: true, hour: 9)
        await unlimited.resync()
        let wanted = unlimited.entries(.primary).count

        let c = try ChainHarness()
        c.engine.limit = 40
        try c.alarm(daily: true)
        try c.alarm(heavy: false, daily: true, hour: 9)

        await c.resync()

        XCTAssertEqual(c.entries(.primary).count, wanted)
        XCTAssertEqual(c.entries(.backup).count, 40 - wanted)
        XCTAssertEqual(c.h.scheduler.lastIssue, .limitReached(scheduled: 40))
    }

    func testBackupsGiveWayToANewOrdinaryAlarm() async throws {
        let c = try ChainHarness()
        c.engine.limit = 30
        try c.alarm()
        await c.resync()
        XCTAssertEqual(c.entries(.backup).count, 29)

        try c.alarm(heavy: false, hour: 9)
        await c.resync()

        XCTAssertEqual(c.live(.primary), [c.t(), c.t(120)])
        XCTAssertEqual(c.live(.backup), (1...28).map { c.t($0) })
    }

    func testAHeavyPrimaryRefusedAtTheLimitHasNoBackupsAndNoRecord() async throws {
        let c = try ChainHarness()
        c.engine.limit = 1
        try c.alarm(heavy: false, hour: 6)
        try c.alarm()

        await c.resync()

        XCTAssertEqual(c.engine.scheduled.count, 1)
        XCTAssertTrue(c.entries(.backup).isEmpty)
        XCTAssertTrue(try c.sessions().isEmpty)
    }

    // MARK: A primary that could not be scheduled

    /// A daily alarm whose Tuesday primary the engine refuses, while it accepts everything else.
    private func stageAFailedPrimary() async throws -> (c: ChainHarness, alarm: WakeAlarm) {
        let c = try ChainHarness()
        let alarm = try c.alarm(daily: true)
        let refused = c.t()
        c.engine.failureForRequest = { request in
            request.fireDate == refused ? .other("refused") : nil
        }
        await c.resync()
        return (c, alarm)
    }

    private func assertNothingLeftForTuesday(_ c: ChainHarness, line: UInt = #line) throws {
        XCTAssertNil(try c.session(), "record", line: line)
        XCTAssertTrue(
            c.entries(.backup).allSatisfy { $0.occurrence.originalFireDate != c.t() }, "backups", line: line)
        XCTAssertTrue((1...29).allSatisfy { c.count(at: c.t($0)) == 0 }, "alarms", line: line)
    }

    func testAFailedPrimaryWithBackupsKeepsItsRecord() async throws {
        let (c, _) = try await stageAFailedPrimary()

        XCTAssertNotNil(try c.session())
        XCTAssertNotNil(c.h.scheduler.lastIssue)
        XCTAssertEqual(c.live(.backup).prefix(29).map { $0 }, (1...29).map { c.t($0) })

        c.h.clock.now = c.t(1)
        XCTAssertTrue(try c.isActive(at: c.t(1)))
    }

    func testAFailedPrimaryOfADeletedAlarmLeavesNothing() async throws {
        let (c, alarm) = try await stageAFailedPrimary()
        c.h.context.delete(alarm)
        try c.h.context.save()
        await c.resync()
        try assertNothingLeftForTuesday(c)
    }

    func testAFailedPrimaryOfAnAlarmTurnedOffLeavesNothing() async throws {
        let (c, alarm) = try await stageAFailedPrimary()
        try c.edit(alarm) { $0.isEnabled = false }
        await c.resync()
        try assertNothingLeftForTuesday(c)
    }

    func testAFailedPrimaryThatIsSkippedLeavesNothing() async throws {
        let (c, alarm) = try await stageAFailedPrimary()
        alarm.skippedOccurrence = c.t()
        try c.h.context.save()
        await c.resync()
        try assertNothingLeftForTuesday(c)
    }

    func testAFailedPrimaryMovedToAnotherTimeLeavesNothing() async throws {
        let (c, alarm) = try await stageAFailedPrimary()
        try c.edit(alarm) { $0.hour = 8 }
        await c.resync()
        try assertNothingLeftForTuesday(c)
    }

    func testAFailedPrimaryWithRingAlarmsOffLeavesNothing() async throws {
        let (c, _) = try await stageAFailedPrimary()
        await c.h.scheduler.setRingAlarmsOnThisDevice(false)
        try assertNothingLeftForTuesday(c)
    }

    // MARK: No alarm, no challenge (HS-14)

    func testRingAlarmsOffOvernightLeavesNoChallenge() async throws {
        let c = try ChainHarness()
        let alarm = try c.alarm(daily: true)
        await c.resync()

        c.h.clock.now = c.r.date(day: 21, hour: 22)
        await c.h.scheduler.setRingAlarmsOnThisDevice(false)

        XCTAssertTrue(try c.sessions().isEmpty)
        XCTAssertFalse(try c.isActive(at: c.t()))
        XCTAssertFalse(ChallengeSessions.isLocked(alarmID: alarm.id, in: try c.sessions(), now: c.t()))
        XCTAssertTrue(ChallengeSessions.newlyExhausted(try c.sessions(), now: c.t(31)).isEmpty)

        c.h.clock.now = c.r.date(day: 21, hour: 22, minute: 5)
        await c.h.scheduler.setRingAlarmsOnThisDevice(true)

        XCTAssertNotNil(try c.session())
        XCTAssertEqual(c.entries(.backup).count, 87)
    }

    func testDeniedPermissionOvernightLeavesNoChallenge() async throws {
        let c = try ChainHarness()
        try c.alarm(daily: true)
        await c.resync()

        c.engine.authorization = .denied
        c.h.clock.now = c.r.date(day: 21, hour: 22)
        await c.resync()

        XCTAssertTrue(try c.sessions().isEmpty)
        XCTAssertTrue(c.engine.cancelledIDs.isEmpty)
    }

    func testAnUndeterminedPermissionKeepsTheRecords() async throws {
        let c = try ChainHarness()
        try c.alarm(daily: true)
        await c.resync()
        let before = try c.sessions()
        XCTAssertFalse(before.isEmpty)

        c.engine.authorization = .notDetermined
        await c.resync()

        XCTAssertEqual(try c.sessions(), before)
    }

    func testAFailedReadWhileTurningRingAlarmsOffKeepsTheRecords() async throws {
        let c = try ChainHarness()
        try c.alarm(daily: true)
        await c.resync()
        let before = try c.sessions()
        XCTAssertFalse(before.isEmpty)

        c.engine.liveReadFailure = .other("no list")
        await c.h.scheduler.setRingAlarmsOnThisDevice(false)

        XCTAssertEqual(try c.sessions(), before)
    }

    func testLeftoverBackupsDoNotKeepADeletedAlarmAlive() async throws {
        let c = try ChainHarness()
        let alarm = try c.alarm()
        await c.resync()
        XCTAssertNotNil(try c.session())

        c.h.context.delete(alarm)
        try c.h.context.save()
        await c.resync()

        XCTAssertTrue(try c.sessions().isEmpty)
        XCTAssertTrue(c.engine.scheduled.isEmpty)
    }

    // MARK: A running chain survives every resync

    /// A one-time alarm, scheduled, with the clock moved to `minute` and everything due until then rung and
    /// stopped.
    private func stageARing(minute: Int = 3, check: Bool = false) async throws -> (c: ChainHarness, alarm: WakeAlarm) {
        let c = try ChainHarness()
        let alarm = try c.alarm(check: check)
        await c.resync()
        c.h.clock.now = c.t(minute, 30)
        await c.ringDue()
        return (c, alarm)
    }

    /// The same with a Wake-Up Check at 07:06, finished at 07:03.
    private func stageAFinishedAlarmWithACheck() async throws -> (c: ChainHarness, alarm: WakeAlarm) {
        let (c, alarm) = try await stageARing(check: true)
        try c.complete()
        await c.resync()
        return (c, alarm)
    }

    func testAResyncDuringTheRingKeepsTheChainOfAOneTimeAlarm() async throws {
        let (c, alarm) = try await stageARing()
        let cancelled = c.engine.cancelledIDs.count

        await c.resync()

        XCTAssertFalse(alarm.isEnabled)
        XCTAssertEqual(c.engine.cancelledIDs.count, cancelled)
        XCTAssertEqual(c.live(.backup), (4...29).map { c.t($0) })
    }

    func testACancelledSlotIsNotScheduledAgain() async throws {
        let c = try ChainHarness()
        try c.alarm()
        await c.resync()
        let slot = c.t(5)
        let entry = try XCTUnwrap(c.entries(.backup).first { $0.occurrence.fireDate == slot })
        let ref = entry.occurrence.ref
        c.records.update(ref) { $0.cancelledSlots = [slot] }
        await c.engine.cancel(id: entry.alarmKitID)

        await c.resync()
        await c.resync()

        XCTAssertEqual(c.count(at: slot), 0)
        XCTAssertEqual(c.live(.backup).count, 28)
    }

    func testAFinishedChallengeWithoutACheckEndsTheChain() async throws {
        let (c, _) = try await stageARing()
        try c.complete()

        await c.resync()

        XCTAssertTrue(c.ahead(.backup).isEmpty)
        XCTAssertTrue(c.engine.scheduled.isEmpty)
    }

    func testTheCheckAndTheBackupsAfterItStayUntilItIsAnswered() async throws {
        let (c, _) = try await stageAFinishedAlarmWithACheck()

        XCTAssertEqual(c.ahead(.wakeUpCheck), [c.t(6)])
        XCTAssertEqual(c.ahead(.backup), (7...29).map { c.t($0) })

        let ref = try XCTUnwrap(try c.session()).ref
        c.h.scheduler.handledProvider = { HandledOccurrences(resolvedWakeUpChecks: [ref]) }
        await c.resync()

        XCTAssertTrue(c.engine.scheduled.isEmpty)
    }

    func testAFinishedAlarmStaysFinishedWhenItsCheckGoesAway() async throws {
        let changes: [(String, @MainActor (ChainHarness, WakeAlarm) async throws -> Void)] = [
            ("alarm deleted", { c, alarm in
                c.h.context.delete(alarm)
                try c.h.context.save()
                await c.resync()
            }),
            ("check turned off", { c, alarm in
                try c.edit(alarm) { $0.wakeUpCheckEnabled = false }
                await c.resync()
            }),
            ("no notifications", { c, _ in
                c.h.scheduler.includeWakeUpChecks = false
                await c.resync()
            }),
            ("ring alarms off", { c, _ in
                await c.h.scheduler.setRingAlarmsOnThisDevice(false)
            }),
        ]
        for (name, change) in changes {
            let (c, alarm) = try await stageAFinishedAlarmWithACheck()
            c.h.clock.now = c.t(4)

            try await change(c, alarm)

            XCTAssertTrue(c.engine.scheduled.isEmpty, name)
            XCTAssertNotNil(try c.session(), name)
            XCTAssertNil(try c.session()?.checkAt, name)
            XCTAssertFalse(try c.isActive(at: c.t(6)), name)
            XCTAssertFalse(try c.isActive(at: c.t(7)), name)
        }
    }

    func testAPassWithoutPermissionCancelsNothing() async throws {
        let (c, _) = try await stageAFinishedAlarmWithACheck()
        c.h.clock.now = c.t(4)
        let cancelled = c.engine.cancelledIDs
        let held = Set(c.engine.scheduled.keys)
        c.engine.authorization = .denied

        await c.resync()

        XCTAssertEqual(c.engine.cancelledIDs, cancelled)
        XCTAssertEqual(Set(c.engine.scheduled.keys), held)
        XCTAssertNil(try c.session()?.checkAt)
        XCTAssertFalse(try c.isActive(at: c.t(6)))
        XCTAssertFalse(try c.isActive(at: c.t(7)))
    }

    func testAnAlarmThatStartsRingingDuringThePassKeepsItsChain() async throws {
        let c = try ChainHarness()
        let alarm = try c.alarm()
        await c.resync()
        let primary = try XCTUnwrap(c.entries(.primary).first)
        c.h.clock.now = c.t(0, -0.1)
        let clock = c.h.clock
        let engine = c.engine
        let ringAt = c.t()
        engine.beforeLiveRead = {
            engine.setState(.alerting, for: primary.alarmKitID)
            clock.now = ringAt
        }

        await c.resync()

        XCTAssertFalse(alarm.isEnabled)
        XCTAssertNotNil(try c.session())
        XCTAssertEqual(c.live(.backup), (1...29).map { c.t($0) })
        XCTAssertTrue(c.engine.cancelledIDs.isEmpty)
        // Birdi was killed: another reader of the same defaults opens the challenge.
        let again = try ChallengeSessionStore(defaults: c.h.defaults).load()
        XCTAssertNotNil(ChallengeSessions.active(again, now: c.t(0, 30), showing: nil))
    }

    func testAnAlarmStartingDuringThePassGetsNoSecondAlarmForItsMinute() async throws {
        for (minute, kind) in [(6, OccurrenceKind.wakeUpCheck), (8, OccurrenceKind.backup)] {
            let (c, _) = try await stageARing(check: true)
            await c.resync()
            c.h.clock.now = c.t(minute, -0.1)
            await c.ringDue()
            let entry = try XCTUnwrap(c.entries(kind).first { $0.occurrence.fireDate == c.t(minute) })
            let before = try c.sessions()
            let clock = c.h.clock
            let engine = c.engine
            let ringAt = c.t(minute)
            engine.beforeLiveRead = {
                engine.setState(.alerting, for: entry.alarmKitID)
                clock.now = ringAt
            }

            await c.resync()

            XCTAssertEqual(c.count(at: c.t(minute)), 1, "minute \(minute)")
            XCTAssertFalse(c.engine.cancelledIDs.contains(entry.alarmKitID), "minute \(minute)")
            XCTAssertEqual(try c.sessions(), before, "minute \(minute)")
        }
    }

    func testNoBackupSharesTheMinuteOfARetainedCheck() async throws {
        let (c, _) = try await stageARing(check: true)

        await c.resync()

        XCTAssertEqual(c.count(at: c.t(6)), 1)
        XCTAssertEqual(c.ahead(.wakeUpCheck), [c.t(6)])
        let calls = c.engine.scheduleCallCount
        let cancelled = c.engine.cancelledIDs.count
        await c.resync()
        await c.resync()
        XCTAssertEqual(c.engine.scheduleCallCount, calls)
        XCTAssertEqual(c.engine.cancelledIDs.count, cancelled)
    }

    func testRemovingTheCheckOfAFinishedAlarmEndsItsChain() async throws {
        let (c, _) = try await stageAFinishedAlarmWithACheck()
        c.h.clock.now = c.t(4)
        let check = try XCTUnwrap(c.entries(.wakeUpCheck).first)

        await c.h.scheduler.removeCheck(check)

        XCTAssertTrue(c.engine.scheduled.isEmpty)
        XCTAssertTrue(c.entries(.wakeUpCheck).isEmpty)
        XCTAssertFalse(try c.isActive(at: c.t(6)))
    }

    func testRemovingTheCheckOfAnUnfinishedAlarmGivesItsMinuteABackup() async throws {
        let (c, _) = try await stageARing(check: true)
        await c.resync()
        c.h.clock.now = c.t(4)
        await c.ringDue()
        let before = Set(c.entries(.backup).filter { $0.occurrence.fireDate > c.t(4) }.map(\.alarmKitID))
        let check = try XCTUnwrap(c.entries(.wakeUpCheck).first)

        await c.h.scheduler.removeCheck(check)

        XCTAssertTrue(c.entries(.wakeUpCheck).isEmpty)
        XCTAssertEqual(c.count(at: c.t(6)), 1)
        XCTAssertEqual(c.ahead(.backup), (5...29).map { c.t($0) })
        XCTAssertTrue(before.isSubset(of: Set(c.engine.scheduled.keys)))
    }

    func testFinishingWhileAPassSchedulesStopsTheBackups() async throws {
        let c = try ChainHarness()
        try c.alarm()
        let records = c.records
        let ringAt = c.t()
        let fifth = c.t(5)
        let now = c.h.clock.now
        c.engine.onSchedule = { request in
            guard request.fireDate == fifth, let session = try? records.load().first else { return }
            XCTAssertEqual(session.alarmTime, ringAt)
            records.update(session.ref) { $0.complete(now: now) }
        }

        await c.resync()

        XCTAssertEqual(c.live(.backup), (1...5).map { c.t($0) })
        await c.resync()
        XCTAssertTrue(c.live(.backup).isEmpty)
    }

    func testAnAlertingBackupIsNeverCancelled() async throws {
        let (c, _) = try await stageARing()
        c.h.clock.now = c.t(4)
        let ringing = try XCTUnwrap(c.entries(.backup).first { $0.occurrence.fireDate == c.t(4) })
        c.engine.setState(.alerting, for: ringing.alarmKitID)
        try c.complete()

        await c.resync()

        XCTAssertFalse(c.engine.cancelledIDs.contains(ringing.alarmKitID))
        XCTAssertTrue(c.ahead(.backup).isEmpty)
    }

    func testHeavySleeperTurnedOnAfterTheRingStartsNoChallengeToday() async throws {
        for stillRinging in [false, true] {
            let c = try ChainHarness()
            let alarm = try c.alarm(heavy: false, daily: true, check: true)
            await c.resync()
            let primary = try XCTUnwrap(c.entries(.primary).first)
            c.h.clock.now = c.t()
            if stillRinging {
                c.engine.setState(.alerting, for: primary.alarmKitID)
            } else {
                await c.ringDue()
                await c.resync()
            }
            c.h.clock.now = c.t(3)

            try c.edit(alarm) { $0.heavySleeper.isEnabled = true }
            await c.resync()

            let name = "still ringing \(stillRinging)"
            XCTAssertNil(try c.session(), name)
            XCTAssertFalse(try c.isActive(at: c.t(3)), name)
            XCTAssertFalse(
                ChallengeSessions.isLocked(alarmID: alarm.id, in: try c.sessions(), now: c.t(3)), name)
            XCTAssertEqual(c.count(at: c.t(6)), 1, name)
            XCTAssertEqual(c.count(at: c.t(4)), 0, name)
            XCTAssertNotNil(try c.session(c.t(1440)), name)
            XCTAssertTrue(c.live(.backup).contains(c.t(1441)), name)
        }
    }

    func testALostRecordComesBackWhileItsBackupsAreLive() async throws {
        let (c, _) = try await stageARing()
        await c.resync()
        c.h.defaults.removeObject(forKey: "birdi.challengeSessions.v1")
        let cancelled = c.engine.cancelledIDs.count

        await c.resync()

        XCTAssertNotNil(try c.session())
        XCTAssertEqual(c.ahead(.backup), (4...29).map { c.t($0) })
        XCTAssertEqual(c.engine.cancelledIDs.count, cancelled)
    }

    // MARK: Replacing outdated alarms

    /// The primary as it was scheduled, then `change`, then one more pass.
    private func stageAnEdit(
        heavy: Bool = false, _ change: (inout AlarmDraft) -> Void
    ) async throws -> (c: ChainHarness, old: ScheduledOccurrence, new: ScheduledOccurrence) {
        let c = try ChainHarness()
        let alarm = try c.alarm(heavy: heavy)
        await c.resync()
        let old = try XCTUnwrap(c.entries(.primary).first)
        try c.edit(alarm, change)
        await c.resync()
        XCTAssertEqual(c.entries(.primary).count, 1)
        let new = try XCTUnwrap(c.entries(.primary).first)
        return (c, old, new)
    }

    private func assertReplaced(
        _ c: ChainHarness, _ old: ScheduledOccurrence, _ new: ScheduledOccurrence, line: UInt = #line
    ) {
        let scheduled = c.engine.calls.firstIndex(of: .schedule(new.alarmKitID, c.t()))
        let cancelled = c.engine.calls.firstIndex(of: .cancel(old.alarmKitID))
        XCTAssertNotEqual(old.alarmKitID, new.alarmKitID, line: line)
        XCTAssertNotNil(scheduled, line: line)
        XCTAssertNotNil(cancelled, line: line)
        XCTAssertLessThan(scheduled ?? .max, cancelled ?? .min, line: line)
        XCTAssertNil(c.engine.scheduled[old.alarmKitID], line: line)
    }

    func testAReplacementIsScheduledBeforeTheOldAlarmIsCancelled() async throws {
        let (c, old, new) = try await stageAnEdit { $0.heavySleeper.isEnabled = true }

        assertReplaced(c, old, new)
        XCTAssertEqual(c.engine.scheduled[new.alarmKitID]?.metadata.hasChallenge, true)
        XCTAssertEqual(c.live(.backup).count, 29)
    }

    func testAToneOrLabelChangeReplacesTheAlarm() async throws {
        let tone = try await stageAnEdit { $0.audio.primaryAlarmSoundID = "soft_bell" }
        assertReplaced(tone.c, tone.old, tone.new)
        XCTAssertEqual(tone.c.engine.scheduled[tone.new.alarmKitID]?.toneFileName, "soft_bell.caf")

        let label = try await stageAnEdit { $0.label = "Gym" }
        assertReplaced(label.c, label.old, label.new)
        XCTAssertEqual(label.c.engine.scheduled[label.new.alarmKitID]?.title, "Gym")
    }

    func testAnEntryWithoutASignatureIsReplacedOnce() async throws {
        let c = try ChainHarness()
        try c.alarm()
        await c.resync()
        c.h.store.save(c.h.store.load().map {
            ScheduledOccurrence(alarmKitID: $0.alarmKitID, occurrence: $0.occurrence)
        })
        let old = Set(c.h.store.load().map(\.alarmKitID))

        await c.resync()

        XCTAssertTrue(old.isDisjoint(with: c.engine.scheduled.keys))
        XCTAssertEqual(c.engine.scheduled.count, 30)
        let calls = c.engine.calls
        await c.resync()
        XCTAssertEqual(c.engine.calls, calls)
    }

    func testAnAlarmAboutToRingOrRingingIsNotReplaced() async throws {
        for ringing in [false, true] {
            let c = try ChainHarness()
            let alarm = try c.alarm(heavy: false)
            await c.resync()
            let old = try XCTUnwrap(c.entries(.primary).first)
            if ringing {
                c.engine.setState(.alerting, for: old.alarmKitID)
            } else {
                c.h.clock.now = c.t(-1, -30)
            }
            try c.edit(alarm) { $0.label = "Gym" }

            await c.resync()

            XCTAssertNotNil(c.engine.scheduled[old.alarmKitID], "ringing \(ringing)")
            XCTAssertFalse(c.engine.cancelledIDs.contains(old.alarmKitID), "ringing \(ringing)")
        }
    }

    func testARefusedReplacementKeepsTheOldAlarm() async throws {
        let c = try ChainHarness()
        let alarm = try c.alarm(heavy: false)
        await c.resync()
        let old = try XCTUnwrap(c.entries(.primary).first)
        c.engine.scheduleFailure = .other("refused")
        try c.edit(alarm) { $0.label = "Gym" }

        await c.resync()

        XCTAssertNotNil(c.engine.scheduled[old.alarmKitID])
        XCTAssertEqual(c.entries(.primary), [old])
        XCTAssertNotNil(c.h.scheduler.lastIssue)
    }
}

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
}

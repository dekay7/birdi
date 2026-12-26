import BirdiCore
import BirdiShared
import SwiftData
import SwiftUI
import XCTest

@testable import Birdi

/// The whole services graph on the fake engine, with one one-time Heavy Sleeper alarm: Tap, 50, ringing Tuesday
/// 2026-12-22 at 07:00. A second rig on the same phone stands for a relaunch.
@MainActor
struct ChallengeRig {
    let services: AppServices
    let engine: FakeAlarmEngine
    let defaults: UserDefaults
    let clock: TestClock
    let screen: FakeScreen
    let launch: ChallengeLaunch
    let calendar: Calendar

    /// `phone` is an earlier rig whose engine and defaults outlive the process.
    init(phone: ChallengeRig? = nil) {
        let calendar = SchedulerHarness.newCalendar()
        let clock = phone?.clock
            ?? TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let engine = phone?.engine ?? FakeAlarmEngine()
        let defaults = phone?.defaults ?? UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let screen = FakeScreen(brightness: 0.6)
        let launch = ChallengeLaunch()
        self.services = AppServices.make(
            engine: engine, inMemory: true, defaults: defaults, isPad: false,
            bedsideEnvironment: .fake(screen: screen), challengeLaunch: launch,
            now: { clock.now }, calendar: { calendar })
        self.engine = engine
        self.defaults = defaults
        self.clock = clock
        self.screen = screen
        self.launch = launch
        self.calendar = calendar
    }

    var challenges: ChallengeCoordinator { services.challenges }
    var bedside: BedsideCoordinator { services.bedside }
    var store: ChallengeSessionStore { ChallengeSessionStore(defaults: defaults) }

    /// Tuesday's alarm time, or `minute` and `second` after it.
    func t(_ minute: Int = 0, _ second: Double = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
            .addingTimeInterval(Double(minute) * 60 + second)
    }

    func draft(heavy: Bool = true, type: ChallengeType = .tap, check: Bool = false) -> AlarmDraft {
        var draft = AlarmDraft.newAlarm()
        draft.label = "Up"
        draft.repeatDays = []
        draft.wakeUpCheckEnabled = check
        draft.heavySleeper = HeavySleeperConfig(isEnabled: heavy, challengeType: type, targetCount: 50)
        return draft
    }

    @discardableResult
    func create(heavy: Bool = true, type: ChallengeType = .tap, check: Bool = false) async throws -> WakeAlarm {
        if check { services.scheduler.includeWakeUpChecks = true }
        await services.library.create(draft(heavy: heavy, type: type, check: check))
        return try XCTUnwrap(try services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>()).first)
    }

    func entry(_ kind: OccurrenceKind, _ minute: Int = 0) throws -> ScheduledOccurrence {
        try XCTUnwrap(
            services.scheduler.scheduledEntries().first {
                $0.occurrence.kind == kind && $0.occurrence.fireDate == t(minute)
            })
    }

    /// What the live stream would deliver now.
    func deliverLive() async {
        services.scheduler.ringObserver?(await engine.liveAlarms())
    }

    /// The alarms due before `date` rang and are gone.
    func pass(to date: Date) async {
        clock.now = date
        for entry in services.scheduler.scheduledEntries() where entry.occurrence.fireDate < date {
            await engine.cancel(id: entry.alarmKitID)
        }
    }

    /// Sets the clock to `minute` and lets that alarm start ringing.
    @discardableResult
    func ring(_ kind: OccurrenceKind, _ minute: Int = 0) async throws -> UUID {
        let entry = try entry(kind, minute)
        await pass(to: t(minute))
        engine.setState(.alerting, for: entry.alarmKitID)
        await deliverLive()
        return entry.alarmKitID
    }

    func session() throws -> ChallengeSession? {
        try store.load().first
    }

    func backups() -> [ScheduledOccurrence] {
        services.scheduler.scheduledEntries().filter { $0.occurrence.kind == .backup }
    }

    func records() throws -> [WakeRecord] {
        try services.container.mainContext.fetch(FetchDescriptor<WakeRecord>())
    }

    /// The challenge on screen, or nil.
    var shown: ChallengeSession? {
        if case .challenge(let session)? = challenges.screen { return session }
        return nil
    }

    var alarmInfo: ActiveAlarmInfo? {
        if case .activeAlarm(let info)? = bedside.route { return info }
        return nil
    }
}

@MainActor
final class ChallengeCoordinatorTests: XCTestCase {
    // MARK: Ring, start, 50 attempts, quiet (HS-02)

    func testARingingHeavySleeperAlarmShowsItsSessionAndTheAlarmTime() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        let id = try await rig.ring(.backup, 2)

        XCTAssertEqual(rig.alarmInfo?.alarmKitID, id)
        XCTAssertEqual(rig.alarmInfo?.fireDate, rig.t())
        XCTAssertEqual(rig.alarmInfo?.challenge?.alarmTime, rig.t())
        XCTAssertTrue(rig.challenges.isRinging)
        XCTAssertNil(rig.challenges.screen, "it keeps ringing until Start challenge")
        XCTAssertTrue(rig.engine.stoppedIDs.isEmpty)
    }

    func testSlideToWakeDoesNotStopAHeavySleeperAlarm() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        try await rig.ring(.primary)

        await rig.bedside.slideToWake()

        XCTAssertTrue(rig.engine.stoppedIDs.isEmpty)
        XCTAssertNotNil(rig.alarmInfo)
    }

    func testStartChallengeStopsTheRingWithoutCountingProgress() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        let id = try await rig.ring(.primary)

        rig.challenges.startChallenge()

        XCTAssertEqual(rig.bedside.route, .challenge)
        XCTAssertEqual(rig.shown?.progress, 0)
        XCTAssertNil(rig.shown?.lastProgressAt)
        let stopped = await waitUntil { rig.engine.stoppedIDs == [id] }
        XCTAssertTrue(stopped)
        await rig.deliverLive()
        XCTAssertEqual(rig.bedside.route, .challenge)
        XCTAssertNotNil(rig.shown)
    }

    func testARingThatEndsUnstartedOpensTheChallenge() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        let id = try await rig.ring(.primary)

        // Stop on the system banner.
        await rig.engine.cancel(id: id)
        await rig.deliverLive()

        XCTAssertEqual(rig.bedside.route, .challenge)
        XCTAssertNotNil(rig.shown)
    }

    func testFinishingTheChallengeStopsTheRingAndCancelsTheChain() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        try await rig.ring(.primary)
        rig.challenges.startChallenge()
        let backups = Set(rig.backups().map(\.alarmKitID))
        XCTAssertEqual(backups.count, 29)

        for _ in 1...50 { rig.challenges.attempt() }

        XCTAssertEqual(rig.challenges.screen, .done(ChallengeResult(hasCheckAhead: false, earlyAlarmTime: nil)))
        XCTAssertEqual(try rig.session()?.completedAt, rig.t())
        let cancelled = await waitUntil { backups.isSubset(of: rig.engine.cancelledIDs) }
        XCTAssertTrue(cancelled)
        XCTAssertEqual(try rig.records().map(\.challengeCompleted), [.tap])
        await rig.services.scheduler.resyncAll(reason: .foreground)
        XCTAssertEqual(try rig.records().count, 1, "no second row")
        XCTAssertTrue(rig.engine.scheduled.isEmpty)
    }

    func testARowTheRecorderWroteFirstIsCompletedInPlace() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        try await rig.ring(.primary)
        rig.challenges.startChallenge()
        let stopped = await waitUntil { !rig.engine.stoppedIDs.isEmpty }
        XCTAssertTrue(stopped)
        await rig.services.scheduler.resyncAll(reason: .alarmEvent)
        XCTAssertEqual(try rig.records().count, 1)

        rig.clock.now = rig.t(1)
        for _ in 1...50 { rig.challenges.attempt() }

        XCTAssertEqual(try rig.records().map(\.challengeCompleted), [.tap])
        XCTAssertEqual(try rig.records().map(\.dismissedTime), [rig.t(1)])
    }

    func testClosingTheResultEndsBedsideModeWithTheOldBrightness() async throws {
        let rig = ChallengeRig()
        let alarm = try await rig.create()
        XCTAssertTrue(rig.bedside.start(alarmID: alarm.id, fireDate: rig.t()))
        try await rig.ring(.primary)
        rig.challenges.startChallenge()
        XCTAssertNotNil(rig.bedside.session)
        XCTAssertEqual(rig.screen.brightness, 1)

        for _ in 1...50 { rig.challenges.attempt() }
        rig.challenges.closeResult()

        XCTAssertNil(rig.challenges.screen)
        XCTAssertNil(rig.bedside.route)
        XCTAssertNil(rig.bedside.session)
        XCTAssertEqual(rig.screen.brightness, 0.6)
    }

    func testAnOrdinaryAlarmIsAsBefore() async throws {
        let rig = ChallengeRig()
        try await rig.create(heavy: false)
        let id = try await rig.ring(.primary)

        XCTAssertNil(rig.alarmInfo?.challenge)
        rig.challenges.startChallenge()
        XCTAssertNil(rig.challenges.screen)
        await rig.bedside.slideToWake()
        XCTAssertEqual(rig.engine.stoppedIDs, [id])
        XCTAssertNil(rig.bedside.route)
    }
}

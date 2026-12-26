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
    init(phone: ChallengeRig? = nil, environment: ChallengeEnvironment? = nil) {
        let calendar = SchedulerHarness.newCalendar()
        let clock = phone?.clock
            ?? TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let engine = phone?.engine ?? FakeAlarmEngine()
        let defaults = phone?.defaults ?? UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let screen = FakeScreen(brightness: 0.6)
        let launch = ChallengeLaunch()
        self.services = AppServices.make(
            engine: engine, inMemory: true, defaults: defaults, isPad: false,
            bedsideEnvironment: .fake(screen: screen), challengeEnvironment: environment, challengeLaunch: launch,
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

    // MARK: Every way into Birdi (HS-13, HS-14)

    /// Birdi open since the evening, so a later active scene is not a cold launch.
    private func openRig(type: ChallengeType = .tap, check: Bool = false) async throws -> ChallengeRig {
        let rig = ChallengeRig()
        try await rig.create(type: type, check: check)
        rig.challenges.handleScenePhase(.active)
        return rig
    }

    func testAfterAForceQuitTheChallengeComesBackWithItsCount() async throws {
        let first = try await openRig()
        try await first.ring(.primary)
        first.challenges.startChallenge()
        for _ in 1...23 { first.challenges.attempt() }
        let object = try first.session()?.photoObjectID

        let next = ChallengeRig(phone: first)
        let id = try await next.ring(.backup, 4)
        next.challenges.handleScenePhase(.active)

        XCTAssertEqual(next.shown?.progress, 23)
        XCTAssertEqual(next.shown?.photoObjectID, object)
        XCTAssertEqual(next.bedside.route, .challenge)
        let stopped = await waitUntil { next.engine.stoppedIDs.contains(id) }
        XCTAssertTrue(stopped)
    }

    func testFinishingCoversEveryAlarmThatHasRung() async throws {
        let rig = try await openRig()
        var second = rig.draft()
        second.minute = 5
        await rig.services.library.create(second)
        // Between two backup slots: a due alarm the fake still holds would count as ringing late.
        await rig.pass(to: rig.t(5, 30))
        rig.challenges.startChallenge()

        for _ in 1...50 { rig.challenges.attempt() }

        XCTAssertEqual(try rig.store.load().compactMap(\.completedAt), [rig.t(5, 30), rig.t(5, 30)])
        XCTAssertEqual(try rig.records().map(\.challengeCompleted), [.tap, .tap])
        let quiet = await waitUntil { rig.engine.scheduled.isEmpty }
        XCTAssertTrue(quiet)
    }

    func testReturningFromTheBackgroundOpensTheChallenge() async throws {
        let rig = try await openRig()
        rig.challenges.handleScenePhase(.background)
        await rig.pass(to: rig.t(10))

        rig.challenges.handleScenePhase(.active)

        XCTAssertNotNil(rig.shown)
    }

    func testControlCenterDoesNotSilenceTheRing() async throws {
        let rig = try await openRig()
        try await rig.ring(.primary)
        let route = rig.bedside.route

        rig.challenges.handleScenePhase(.inactive)
        rig.challenges.handleScenePhase(.active)

        XCTAssertEqual(rig.bedside.route, route)
        XCTAssertNil(rig.challenges.screen)
        await Task.yield()
        XCTAssertTrue(rig.engine.stoppedIDs.isEmpty)
    }

    func testTheAlertButtonOpensTheChallengeAtOnce() async throws {
        let rig = try await openRig()
        let id = try await rig.ring(.primary)

        rig.launch.requested(id.uuidString)
        rig.challenges.evaluate()

        XCTAssertNotNil(rig.shown)
        XCTAssertTrue(rig.challenges.opensWithoutFade)
        let stopped = await waitUntil { rig.engine.stoppedIDs == [id] }
        XCTAssertTrue(stopped)
    }

    func testAnUnknownAlarmIDOpensNothing() async throws {
        let quiet = try await openRig()
        quiet.launch.requested(UUID().uuidString)
        quiet.challenges.evaluate()
        XCTAssertNil(quiet.challenges.screen)

        let ringing = try await openRig()
        try await ringing.ring(.primary)
        ringing.launch.requested("not an id")
        ringing.challenges.evaluate()
        XCTAssertNotNil(ringing.shown)
    }

    func testAtTheDeadlineNoChallengeOpens() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        await rig.pass(to: rig.t(30))

        rig.challenges.handleScenePhase(.active)

        XCTAssertNil(rig.challenges.screen)
    }

    func testAShownChallengeEndsAtTheDeadline() async throws {
        let rig = try await openRig()
        try await rig.ring(.primary)
        rig.challenges.startChallenge()

        rig.clock.now = rig.t(30)
        rig.challenges.evaluate()

        XCTAssertEqual(rig.challenges.screen, .ended(hasOtherAlarm: false))
        rig.challenges.closeResult()
        XCTAssertNil(rig.bedside.route)
    }

    func testADuePromptWaitsWhileAChallengeIsOpen() async throws {
        let rig = try await openRig()
        try await rig.ring(.primary)
        rig.challenges.startChallenge()

        XCTAssertTrue(rig.services.wakeUpPrompts.coverBlocked)
    }

    func testAStoppedAlarmBetweenTwoRingsStillShowsTheChallenge() async throws {
        let first = try await openRig()
        await first.pass(to: first.t(10))
        for entry in first.services.scheduler.scheduledEntries() {
            await first.engine.cancel(id: entry.alarmKitID)
        }

        let next = ChallengeRig(phone: first)
        next.challenges.evaluate(opening: true)

        XCTAssertNotNil(next.shown)
    }

    func testWithoutAlarmPermissionNoChallengeOpens() async throws {
        let first = try await openRig()
        first.engine.authorization = .denied
        await first.pass(to: first.t(10))

        let next = ChallengeRig(phone: first)
        next.challenges.evaluate(opening: true)
        next.challenges.handleScenePhase(.active)
        XCTAssertNil(next.challenges.screen)
        let alarmID = try XCTUnwrap(try next.store.load().first).ref.alarmID
        XCTAssertFalse(next.challenges.isLocked(alarmID: alarmID))

        await next.services.scheduler.resyncAll(reason: .launch)

        XCTAssertNil(next.challenges.screen)
        XCTAssertFalse(next.challenges.isLocked(alarmID: alarmID))
        XCTAssertTrue(try next.records().isEmpty)
    }

    func testAFinishedAlarmThatIsDeletedShowsNoChallenge() async throws {
        let rig = ChallengeRig()
        let alarm = try await rig.create()
        rig.challenges.handleScenePhase(.active)
        try await rig.ring(.primary)
        rig.challenges.startChallenge()
        rig.clock.now = rig.t(3)
        for _ in 1...50 { rig.challenges.attempt() }
        rig.challenges.closeResult()
        rig.clock.now = rig.t(4)
        await rig.services.library.delete(alarm)

        rig.challenges.handleScenePhase(.background)
        rig.clock.now = rig.t(7)
        rig.challenges.handleScenePhase(.active)

        XCTAssertNil(rig.challenges.screen)
    }

    func testAColdLaunchForMantraStaysMantra() async throws {
        let first = try await openRig(type: .mantra)

        let next = ChallengeRig(phone: first)
        await next.pass(to: next.t(1))
        next.challenges.evaluate(opening: true)

        XCTAssertEqual(next.services.challengeEnvironment.speechModel.state, .unknown)
        XCTAssertEqual(next.shown?.type, .mantra)
    }

    // MARK: Quiet while busy, and a screen that stays on (D-01)

    /// The challenge open since the ring, Birdi on screen.
    private func startedRig() async throws -> ChallengeRig {
        let rig = try await openRig()
        try await rig.ring(.primary)
        rig.challenges.startChallenge()
        let stopped = await waitUntil { !rig.engine.stoppedIDs.isEmpty }
        XCTAssertTrue(stopped)
        await rig.deliverLive()
        return rig
    }

    /// Lets the engine calls a coordinator started run.
    private func settle() async {
        for _ in 1...20 { await Task.yield() }
    }

    func testProgressCancelsOnlyTheNextBackup() async throws {
        let rig = try await startedRig()
        await rig.pass(to: rig.t(3, 40))
        let fourth = try rig.entry(.backup, 4).alarmKitID
        let fifth = try rig.entry(.backup, 5).alarmKitID
        rig.challenges.attempt()
        let cancelled = rig.engine.cancelledIDs.count

        rig.clock.now = rig.t(3, 50)
        rig.challenges.tick()
        await settle()

        XCTAssertEqual(Array(rig.engine.cancelledIDs.dropFirst(cancelled)), [fourth])
        XCTAssertEqual(try rig.session()?.cancelledSlots, [rig.t(4)])
        await rig.services.scheduler.resyncAll(reason: .foreground)
        XCTAssertFalse(rig.engine.scheduled.values.contains { $0.fireDate == rig.t(4) })

        rig.clock.now = rig.t(4, 50)
        rig.challenges.tick()
        await settle()

        XCTAssertEqual(rig.engine.cancelledIDs.count, cancelled + 1)
        XCTAssertNotNil(rig.engine.scheduled[fifth])
    }

    func testAnOpenScreenIsNotProgress() async throws {
        let rig = try await startedRig()
        let cancelled = rig.engine.cancelledIDs.count

        rig.clock.now = rig.t(0, 50)
        rig.challenges.tick()
        await settle()

        XCTAssertEqual(rig.engine.cancelledIDs.count, cancelled)
        XCTAssertNil(try rig.session()?.lastProgressAt)
    }

    func testABackupRingingUnderTheChallengeGoesOnUntilTheNextAttempt() async throws {
        let rig = try await startedRig()
        let id = try await rig.ring(.backup, 2)

        XCTAssertNotNil(rig.shown)
        XCTAssertEqual(rig.bedside.route, .challenge)
        XCTAssertTrue(rig.challenges.isRinging)
        await settle()
        XCTAssertFalse(rig.engine.stoppedIDs.contains(id))

        rig.challenges.attempt()
        await settle()

        XCTAssertTrue(rig.engine.stoppedIDs.contains(id))
        XCTAssertFalse(rig.challenges.isRinging)
    }

    func testSilenceRingIsNotProgress() async throws {
        let rig = try await startedRig()
        let id = try await rig.ring(.backup, 2)

        rig.challenges.silenceRing()
        await settle()

        XCTAssertTrue(rig.engine.stoppedIDs.contains(id))
        XCTAssertNil(try rig.session()?.lastProgressAt)
        XCTAssertEqual(rig.shown?.progress, 0)
    }

    func testOnlyTheNewestOfTwoRingsGoesOnAndALabAlarmIsLeftAlone() async throws {
        let rig = try await startedRig()
        await rig.pass(to: rig.t(3))
        let older = try rig.entry(.backup, 3).alarmKitID
        let newer = try rig.entry(.backup, 4).alarmKitID
        let lab = UUID()
        rig.services.labRegistry.add(LabEntry(id: lab, variant: "probe", scheduledFor: rig.t(1)))
        rig.engine.insertUntracked(id: lab, fireDate: rig.t(1))
        rig.clock.now = rig.t(4)
        for id in [older, newer, lab] { rig.engine.setState(.alerting, for: id) }

        await rig.deliverLive()
        await settle()

        XCTAssertTrue(rig.engine.stoppedIDs.contains(older))
        XCTAssertFalse(rig.engine.stoppedIDs.contains(newer))
        XCTAssertFalse(rig.engine.stoppedIDs.contains(lab))
    }

    func testACancelledBackupCountsAsSilent() async throws {
        let rig = try await startedRig()
        await rig.pass(to: rig.t(3, 40))
        let fourth = try rig.entry(.backup, 4)
        let fifth = try rig.entry(.backup, 5)
        rig.challenges.attempt()
        rig.clock.now = rig.t(3, 50)
        rig.challenges.tick()
        await settle()

        XCTAssertTrue(rig.challenges.isSilent(fourth))
        XCTAssertFalse(rig.challenges.isSilent(fifth))
        rig.clock.now = rig.t(4, 1)
        await rig.deliverLive()
        XCTAssertEqual(rig.bedside.route, .challenge)
    }

    func testAutoLockIsOffExactlyWhileTheChallengeNeedsTheScreen() async throws {
        let rig = try await openRig()
        try await rig.ring(.primary)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)

        rig.challenges.startChallenge()
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)

        rig.challenges.handleScenePhase(.background)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        rig.challenges.handleScenePhase(.active)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)

        rig.clock.now = rig.t(30)
        rig.challenges.tick()
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
    }

    func testAutoLockComesBackAfterTheResultIsClosed() async throws {
        let rig = try await startedRig()
        for _ in 1...50 { rig.challenges.attempt() }
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)

        rig.challenges.closeResult()

        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
    }

    func testNothingIsCancelledInTheBackground() async throws {
        let rig = try await startedRig()
        await rig.pass(to: rig.t(3, 40))
        rig.challenges.attempt()
        rig.challenges.handleScenePhase(.background)
        let cancelled = rig.engine.cancelledIDs.count

        rig.clock.now = rig.t(3, 50)
        rig.challenges.tick()
        await settle()

        XCTAssertEqual(rig.engine.cancelledIDs.count, cancelled)
    }
}

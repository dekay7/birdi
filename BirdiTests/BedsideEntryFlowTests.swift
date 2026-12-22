import BirdiCore
import BirdiShared
import XCTest

@testable import Birdi

/// Bedside Mode's battery protection and what Home says afterwards (BED-03, D-07), on a fake screen and a fake
/// battery. Time is whatever the test sets, and ticks are driven by hand.
@MainActor
final class BedsideEntryFlowTests: XCTestCase {
    @MainActor
    private struct Rig {
        let services: AppServices
        let screen: FakeScreen
        let battery: FakeBattery
        let defaults: UserDefaults
        let clock: TestClock
        let calendar: Calendar

        /// 07:00 on Tuesday 2026-12-22, the first time the default alarm rings after the rig's clock.
        var fireDate: Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
        }

        var coordinator: BedsideCoordinator { services.bedside }
    }

    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
    }

    /// The whole app graph on `defaults`, with the clock on Monday 2026-12-21 12:00 in New York. Calling it a
    /// second time on the same defaults stands for a relaunch.
    private func makeRig(defaults: UserDefaults? = nil) -> Rig {
        let defaults = defaults ?? makeDefaults()
        let screen = FakeScreen(brightness: 0.6)
        let battery = FakeBattery()
        var environment = BedsideEnvironment.fake(screen: screen)
        environment.battery = battery
        let calendar = SchedulerHarness.newCalendar()
        let clock = TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let services = AppServices.make(
            engine: FakeAlarmEngine(),
            inMemory: true,
            defaults: defaults,
            isPad: false,
            bedsideEnvironment: environment,
            now: { clock.now },
            calendar: { calendar }
        )
        return Rig(
            services: services, screen: screen, battery: battery, defaults: defaults, clock: clock,
            calendar: calendar)
    }

    /// Saves and schedules the default 07:00 alarm.
    @discardableResult
    private func addAlarm(_ rig: Rig) async -> WakeAlarm {
        let alarm = await rig.services.library.create(AlarmDraft.newAlarm())
        await rig.services.scheduler.resyncAll(reason: .launch)
        return alarm
    }

    private func enterBedside(_ rig: Rig, _ alarm: WakeAlarm) throws -> BedsideSession {
        XCTAssertTrue(rig.coordinator.start(alarmID: alarm.id, fireDate: rig.fireDate))
        return try XCTUnwrap(rig.coordinator.session)
    }

    private func unplugged(_ level: Float) -> BatteryReading {
        BatteryReading(level: level, state: .unplugged)
    }

    /// Bedside Mode, ended by the battery falling to 14 percent off power.
    private func runOutOfBattery(_ rig: Rig) async throws {
        let alarm = await addAlarm(rig)
        let session = try enterBedside(rig, alarm)
        rig.battery.reading = unplugged(0.14)
        session.tick()
    }

    // MARK: Running low (BED-03)

    func testBelowFifteenPercentUnpluggedEndsBedsideModeAndLeavesThePausedNotice() async throws {
        let rig = makeRig()
        let alarm = await addAlarm(rig)
        let session = try enterBedside(rig, alarm)
        XCTAssertNil(rig.coordinator.notice)

        rig.battery.reading = unplugged(0.14)
        session.tick()

        XCTAssertFalse(session.isActive)
        XCTAssertNil(rig.coordinator.session)
        XCTAssertNil(rig.coordinator.route)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.coordinator.notice, .pausedForBattery)
    }

    func testThePausedNoticeSurvivesARelaunchUntilDismissed() async throws {
        let first = makeRig()
        try await runOutOfBattery(first)

        let second = makeRig(defaults: first.defaults)
        XCTAssertEqual(second.coordinator.notice, .pausedForBattery)

        second.coordinator.dismissNotice()

        XCTAssertNil(second.coordinator.notice)
        XCTAssertNil(second.defaults.string(forKey: BedsideCoordinator.noticeKey))
        XCTAssertNil(makeRig(defaults: first.defaults).coordinator.notice)
    }

    func testAStoredNoticeThatDoesNotDecodeIsIgnored() {
        let defaults = makeDefaults()
        defaults.set("somethingElse", forKey: BedsideCoordinator.noticeKey)

        XCTAssertNil(makeRig(defaults: defaults).coordinator.notice)
    }

    func testStartingBedsideModeAgainClearsTheNotice() async throws {
        let rig = makeRig()
        try await runOutOfBattery(rig)
        rig.battery.reading = BatteryReading(level: 0.14, state: .charging)
        let alarmID = try XCTUnwrap(rig.services.scheduler.scheduledEntries().first).occurrence.alarmID

        XCTAssertTrue(rig.coordinator.start(alarmID: alarmID, fireDate: rig.fireDate))

        XCTAssertNil(rig.coordinator.notice)
        XCTAssertNil(rig.defaults.string(forKey: BedsideCoordinator.noticeKey))
        rig.coordinator.exitBedside(.swipeUp)
        XCTAssertNil(rig.coordinator.notice, "a swipe up leaves no notice")
    }

    func testChargingOrAnUnknownReadingNeverEndsBedsideMode() async throws {
        let rig = makeRig()
        let alarm = await addAlarm(rig)
        let session = try enterBedside(rig, alarm)

        let harmless: [BatteryReading] = [
            BatteryReading(level: 0.10, state: .charging),
            BatteryReading(level: 0.10, state: .full),
            BatteryReading(level: 0.10, state: .unknown),
            unplugged(-1),
            unplugged(0.15),
        ]
        for reading in harmless {
            rig.battery.reading = reading
            session.tick()
            XCTAssertTrue(session.isActive, "\(reading)")
        }

        XCTAssertNil(rig.coordinator.notice)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testTheBatteryIsMonitoredOnlyWhileBedsideModeIsOn() async throws {
        let rig = makeRig()
        let alarm = await addAlarm(rig)
        XCTAssertFalse(rig.battery.isMonitoring)

        _ = try enterBedside(rig, alarm)
        XCTAssertTrue(rig.battery.isMonitoring)

        rig.coordinator.exitBedside(.swipeUp)
        XCTAssertFalse(rig.battery.isMonitoring)
    }

    func testABatteryThatRanLowDuringACallEndsBedsideModeOnReturn() async throws {
        let rig = makeRig()
        let alarm = await addAlarm(rig)
        let session = try enterBedside(rig, alarm)
        session.suspend()
        rig.battery.reading = unplugged(0.10)

        session.resume()

        XCTAssertNil(rig.coordinator.session)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.coordinator.notice, .pausedForBattery)
    }
}

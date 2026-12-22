import BirdiCore
import BirdiShared
import XCTest

@testable import Birdi

/// Bedside Mode's entry warnings, battery protection and what Home says afterwards (BED-03, D-07, D-15), on a
/// fake screen and a fake battery. Time is whatever the test sets, and ticks are driven by hand.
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
    private func makeRig(defaults: UserDefaults? = nil, volume: Float = 0.5) -> Rig {
        let defaults = defaults ?? makeDefaults()
        let screen = FakeScreen(brightness: 0.6)
        let battery = FakeBattery()
        var environment = BedsideEnvironment.fake(screen: screen)
        environment.battery = battery
        environment.readOutputVolume = { volume }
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
    private func addAlarm(_ rig: Rig, sound: String? = "gentle_birds") async -> WakeAlarm {
        var draft = AlarmDraft.newAlarm()
        draft.audio.preAlarmSoundID = sound
        let alarm = await rig.services.library.create(draft)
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

    // MARK: Entry gates (D-07, D-15)

    private func requestStart(_ rig: Rig, _ alarm: WakeAlarm) {
        rig.coordinator.requestStart(alarmID: alarm.id, fireDate: rig.fireDate)
    }

    /// Nothing is running and nothing was touched.
    private func assertNotStarted(_ rig: Rig, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(rig.coordinator.session, file: file, line: line)
        XCTAssertNil(rig.coordinator.route, file: file, line: line)
        XCTAssertTrue(rig.screen.setCalls.isEmpty, file: file, line: line)
        XCTAssertFalse(rig.battery.isMonitoring, file: file, line: line)
    }

    func testRequestStartWithNothingToWarnAboutStartsAtOnce() async {
        let rig = makeRig()
        let alarm = await addAlarm(rig)
        rig.battery.reading = BatteryReading(level: 0.10, state: .charging)

        requestStart(rig, alarm)

        XCTAssertNil(rig.coordinator.entryAlert)
        XCTAssertNotNil(rig.coordinator.session)
        XCTAssertTrue(rig.battery.isMonitoring)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testOffPowerStartsOnlyAfterTheWarningIsConfirmed() async {
        let rig = makeRig()
        let alarm = await addAlarm(rig)
        rig.battery.reading = unplugged(0.5)

        requestStart(rig, alarm)

        XCTAssertEqual(rig.coordinator.entryAlert, .warnUnplugged)
        assertNotStarted(rig)

        rig.coordinator.confirmEntryAlert()

        XCTAssertNil(rig.coordinator.entryAlert)
        XCTAssertEqual(rig.coordinator.route, .bedside)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testCancellingTheWarningStartsNothing() async {
        let rig = makeRig()
        let alarm = await addAlarm(rig)
        rig.battery.reading = unplugged(0.5)
        requestStart(rig, alarm)

        rig.coordinator.cancelEntryAlert()
        rig.coordinator.confirmEntryAlert()

        XCTAssertNil(rig.coordinator.entryAlert)
        assertNotStarted(rig)
    }

    func testWithBothWarningsEachIsConfirmedInTurn() async {
        let rig = makeRig(volume: 0.04)
        let alarm = await addAlarm(rig)
        rig.battery.reading = unplugged(0.5)

        requestStart(rig, alarm)
        XCTAssertEqual(rig.coordinator.entryAlert, .warnUnplugged)

        rig.coordinator.confirmEntryAlert()
        XCTAssertEqual(rig.coordinator.entryAlert, .warnLowVolume)
        assertNotStarted(rig)

        rig.coordinator.confirmEntryAlert()
        XCTAssertNil(rig.coordinator.entryAlert)
        XCTAssertNotNil(rig.coordinator.session)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testBelowFifteenPercentOffPowerNeverStarts() async {
        let rig = makeRig()
        let alarm = await addAlarm(rig)
        rig.battery.reading = unplugged(0.14)

        for answer in [rig.coordinator.confirmEntryAlert, rig.coordinator.cancelEntryAlert] {
            requestStart(rig, alarm)
            XCTAssertEqual(rig.coordinator.entryAlert, .refuseLowBattery)

            answer()

            XCTAssertNil(rig.coordinator.entryAlert)
            assertNotStarted(rig)
        }
        XCTAssertNil(rig.coordinator.notice, "the alert said it, so Home does not repeat it")
    }

    func testAnAlarmWithNoBundledSoundGetsNoVolumeWarning() async {
        // No sound chosen, and a stored loop that has since left the library. The second is set on the saved
        // alarm itself, because saving a draft swaps an unknown loop for the default.
        for sound in [nil, "light_wind"] {
            let rig = makeRig(volume: 0)
            let alarm = await addAlarm(rig, sound: nil)
            alarm.audio.preAlarmSoundID = sound

            requestStart(rig, alarm)

            XCTAssertNil(rig.coordinator.entryAlert, "\(sound ?? "none")")
            XCTAssertNotNil(rig.coordinator.session)
            rig.coordinator.exitBedside(.swipeUp)
        }
    }
}

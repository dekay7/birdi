import BirdiCore
import BirdiShared
import Foundation
import SwiftData
import XCTest

@testable import Birdi

/// The sunrise engine and the Bedside session's one second tick (SUN-01, SUN-02, SUN-03). Time is whatever the
/// test sets, so nothing waits and nothing reads the real clock.
@MainActor
final class SunriseEngineTests: XCTestCase {
    /// An arbitrary fire time. The window is `minutes` long and ends here.
    private let fireDate = Date(timeIntervalSince1970: 1_800_000_000)

    private func window(minutes: Int = 20) -> WakeWindow {
        WakeWindow(start: fireDate.addingTimeInterval(-Double(minutes) * 60), fireDate: fireDate)
    }

    /// A moment `seconds` before the alarm.
    private func before(_ seconds: Double) -> Date {
        fireDate.addingTimeInterval(-seconds)
    }

    // MARK: The engine

    func testMidRampTheEngineGivesTheEasedBrightnessAndAFrame() {
        let engine = SunriseEngine(window: window(), sunrise: SunriseConfig(isEnabled: true, durationMinutes: 20))

        let output = engine.update(now: before(600))

        XCTAssertEqual(output.screenBrightness ?? -1, SunriseCurve.eased(0.5), accuracy: 1e-12)
        XCTAssertEqual(output.frame, SunriseCurve.frame(at: 0.5))
    }

    func testBeforeTheWindowTheScreenStaysBlackWithNoFrame() {
        let engine = SunriseEngine(window: window(), sunrise: SunriseConfig(isEnabled: true, durationMinutes: 20))

        let output = engine.update(now: before(30 * 60))

        XCTAssertEqual(output.screenBrightness, 0)
        XCTAssertNil(output.frame)
    }

    func testSunriseOffMeansNoRampAtMidWindow() {
        let engine = SunriseEngine(window: window(), sunrise: SunriseConfig(isEnabled: false, durationMinutes: 20))

        let output = engine.update(now: before(600))

        XCTAssertEqual(output.screenBrightness, 0)
        XCTAssertNil(output.frame)
    }

    func testScreenSunriseOffGivesTheSameScreenResultAsSunriseOff() {
        let config = SunriseConfig(isEnabled: true, durationMinutes: 20, useScreenSunrise: false)
        let engine = SunriseEngine(window: window(), sunrise: config)

        for seconds in [1500.0, 1000, 600, 60, 0, -300] {
            let output = engine.update(now: before(seconds))
            XCTAssertEqual(output.screenBrightness, 0, "\(seconds) s before the alarm")
            XCTAssertNil(output.frame, "\(seconds) s before the alarm")
        }
    }

    func testAtAndAfterTheAlarmTimeTheEngineHoldsTheFullSunrise() {
        let engine = SunriseEngine(window: window(), sunrise: SunriseConfig(isEnabled: true, durationMinutes: 20))

        for seconds in [0.0, -1, -90, -3600] {
            let output = engine.update(now: before(seconds))
            XCTAssertEqual(output.screenBrightness, 1, "\(seconds) s before the alarm")
            XCTAssertEqual(output.frame?.kelvin, 5500)
            XCTAssertEqual(output.frame, SunriseCurve.frame(at: 1))
        }
    }

    // MARK: Light updates (SUN-03, D-09)

    func testNothingIsSentToTheLightsWhileWaiting() {
        let engine = SunriseEngine(window: window(), sunrise: SunriseConfig(isEnabled: true, durationMinutes: 20))

        for seconds in stride(from: 3600.0, through: 1201, by: -1) {
            XCTAssertNil(engine.update(now: before(seconds)).light)
        }
    }

    func testTheEngineSendsTheFramesValuesAndTheAccessoriesThenOneFinalCommandAtTheAlarmTime() {
        let ids = [UUID(), UUID()]
        let engine = SunriseEngine(
            window: window(),
            sunrise: SunriseConfig(isEnabled: true, durationMinutes: 20, homeKitAccessoryIDs: ids)
        )

        let first = engine.update(now: before(600))
        XCTAssertEqual(
            first.light,
            LightCommand(
                brightness: SunriseCurve.eased(0.5), kelvin: SunriseCurve.kelvin(at: 0.5), accessoryIDs: ids)
        )
        XCTAssertNil(engine.update(now: before(595)).light, "5 seconds later is too soon")

        // The first tick at the alarm time always sends the one final command.
        let last = engine.update(now: before(0))
        XCTAssertEqual(last.light, LightCommand(brightness: 1, kelvin: 5500, accessoryIDs: ids))
        XCTAssertNil(engine.update(now: before(-1)).light)
        XCTAssertNil(engine.update(now: before(-60)).light)
    }

    func testTheFinalCommandGoesOutEvenRightAfterARampCommand() {
        let engine = SunriseEngine(window: window(), sunrise: SunriseConfig(isEnabled: true, durationMinutes: 20))

        XCTAssertNotNil(engine.update(now: before(1)).light)
        let final = engine.update(now: before(0)).light

        XCTAssertEqual(final?.brightness, 1)
        XCTAssertEqual(final?.kelvin, 5500)
    }

    func testSunriseOffSendsNoLightCommands() {
        let engine = SunriseEngine(window: window(), sunrise: SunriseConfig(isEnabled: false, durationMinutes: 20))

        for seconds in [600.0, 300, 1, 0, -1] {
            XCTAssertNil(engine.update(now: before(seconds)).light)
        }
    }

    func testScreenSunriseOffStillSendsLightCommands() {
        let config = SunriseConfig(isEnabled: true, durationMinutes: 20, useScreenSunrise: false)
        let engine = SunriseEngine(window: window(), sunrise: config)

        let output = engine.update(now: before(600))

        XCTAssertEqual(output.screenBrightness, 0)
        XCTAssertNil(output.frame)
        XCTAssertEqual(output.light?.brightness ?? -1, SunriseCurve.eased(0.5), accuracy: 1e-12)
        XCTAssertEqual(output.light?.kelvin ?? -1, SunriseCurve.kelvin(at: 0.5), accuracy: 1e-9)
    }

    func testTickingEverySecondThroughTwoMinutesSendsOneCommandPerTwelveSecondsToTheLightService() async {
        let ids = [UUID(), UUID()]
        let light = RecordingLight()
        let rig = await makeSessionRig(
            sunrise: SunriseConfig(isEnabled: true, durationMinutes: 20, homeKitAccessoryIDs: ids), light: light)
        let start = rig.tuesday(6, 50)

        for second in 0...120 {
            rig.clock.now = start.addingTimeInterval(Double(second))
            rig.session.tick()
        }
        await settle { light.calls.count >= 11 }
        // Calls run as separate tasks, so compare them in time order (brightness only rises).
        let calls = light.calls.sorted { $0.brightness < $1.brightness }

        XCTAssertTrue((10...11).contains(calls.count), "got \(calls.count)")
        for (index, call) in calls.enumerated() {
            let progress = (600 + Double(index) * 12) / 1200
            XCTAssertEqual(call.brightness, SunriseCurve.eased(progress), accuracy: 1e-12)
            XCTAssertEqual(call.kelvin, SunriseCurve.kelvin(at: progress), accuracy: 1e-9)
            XCTAssertEqual(call.accessoryIDs, ids)
        }
    }

    func testTheSessionSendsNothingToTheLightServiceWithSunriseOff() async {
        let light = RecordingLight()
        let rig = await makeSessionRig(sunrise: SunriseConfig(isEnabled: false, durationMinutes: 20), light: light)

        for second in 0..<60 {
            rig.clock.now = rig.tuesday(6, 50).addingTimeInterval(Double(second))
            rig.session.tick()
        }
        try? await Task.sleep(for: .milliseconds(100))

        XCTAssertTrue(light.calls.isEmpty)
    }

    func testWithScreenSunriseOffTheScreenStaysBlackButTheLightsStillGetUpdates() async {
        let light = RecordingLight()
        let rig = await makeSessionRig(
            sunrise: SunriseConfig(isEnabled: true, durationMinutes: 20, useScreenSunrise: false), light: light)

        rig.clock.now = rig.tuesday(6, 50)
        rig.session.tick()
        await settle { !light.calls.isEmpty }

        XCTAssertEqual(rig.screen.brightness, 0)
        XCTAssertNil(rig.session.frame)
        XCTAssertEqual(light.calls.count, 1)
        XCTAssertEqual(light.calls.first?.brightness ?? -1, SunriseCurve.eased(0.5), accuracy: 1e-12)
    }

    func testALightServiceThatThrowsNeverBlocksOrChangesTheScreen() async {
        let rig = await makeSessionRig(light: ThrowingLight())
        rig.clock.now = rig.tuesday(6, 50)

        rig.session.tick()
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(rig.screen.brightness ?? -1, SunriseCurve.eased(0.5), accuracy: 1e-12)
        XCTAssertTrue(rig.session.isActive)
    }

    /// Waits, in short real sleeps, until `condition` holds or about two seconds have passed.
    private func settle(_ condition: () -> Bool) async {
        var waited = 0
        while !condition(), waited < 400 {
            try? await Task.sleep(for: .milliseconds(5))
            waited += 1
        }
    }

    // MARK: The session's tick

    /// A running Bedside session on the real library and scheduler over the fake engine and an in-memory store.
    /// The clock starts Monday 2026-12-21 12:00 in New York; the default alarm is 07:00 on weekdays with a
    /// 20 minute sunrise, so the session is for Tuesday 07:00 and its window opens at 06:40.
    @MainActor
    private struct SessionRig {
        let services: AppServices
        let screen: FakeScreen
        let clock: TestClock
        let calendar: Calendar
        let alarm: WakeAlarm
        let fireDate: Date
        let session: BedsideSession

        /// A time on Tuesday 2026-12-22 in New York.
        func tuesday(_ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
            calendar.date(
                from: DateComponents(year: 2026, month: 12, day: 22, hour: hour, minute: minute, second: second))!
        }
    }

    private func makeSessionRig(
        brightness: Double = 0.6,
        sunrise: SunriseConfig = SunriseConfig(),
        light: any LightControlService = NoOpLightControlService()
    ) async -> SessionRig {
        let calendar = SchedulerHarness.newCalendar()
        let clock = TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let screen = FakeScreen(brightness: brightness)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        // A peek never ends by itself here, so a test can tick while it is still on.
        let environment = BedsideEnvironment(screen: screen, sleep: BedsideEnvironment.hourSleep, light: light)
        let services = AppServices.make(
            engine: FakeAlarmEngine(authorization: .authorized),
            inMemory: true,
            defaults: defaults,
            isPad: false,
            bedsideEnvironment: environment,
            now: { clock.now },
            calendar: { calendar }
        )
        var draft = AlarmDraft.newAlarm()
        draft.sunrise = sunrise
        let alarm = await services.library.create(draft)
        let fireDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
        let session = BedsideSession(
            alarmID: alarm.id,
            fireDate: fireDate,
            services: services,
            environment: environment,
            defaults: defaults,
            onExit: { _ in }
        )
        _ = session.enter()
        return SessionRig(
            services: services,
            screen: screen,
            clock: clock,
            calendar: calendar,
            alarm: alarm,
            fireDate: fireDate,
            session: session
        )
    }

    func testATickInsideTheWindowDrivesTheScreenAlongTheEasedCurveAndPublishesTheFrame() async {
        let rig = await makeSessionRig()
        rig.clock.now = rig.tuesday(6, 50)

        rig.session.tick()

        XCTAssertEqual(rig.screen.brightness ?? -1, SunriseCurve.eased(0.5), accuracy: 1e-12)
        XCTAssertEqual(rig.session.frame, SunriseCurve.frame(at: 0.5))
    }

    func testEveryTickReappliesTheTargetSoAnOutsideChangeIsOverwritten() async {
        let rig = await makeSessionRig()
        rig.clock.now = rig.tuesday(6, 50)
        let calls = rig.screen.setCalls.count

        rig.session.tick()
        // Auto-Brightness moves the hardware value between ticks.
        rig.screen.brightness = 0.9
        rig.session.tick()

        let applied = Array(rig.screen.setCalls.dropFirst(calls))
        XCTAssertEqual(applied.count, 2, "both ticks set the brightness, even though the value did not change")
        XCTAssertEqual(applied[0], applied[1])
        XCTAssertEqual(rig.screen.brightness ?? -1, SunriseCurve.eased(0.5), accuracy: 1e-12)
    }

    func testPeekingWhileWaitingAppliesTenPercent() async {
        let rig = await makeSessionRig()
        rig.clock.now = rig.tuesday(6, 30)

        rig.session.peek()
        rig.session.tick()

        XCTAssertTrue(rig.session.isPeeking)
        XCTAssertEqual(rig.screen.brightness, BedsideSession.peekBrightness)
    }

    func testPeekingMidRampTheBrighterRampValueWins() async {
        let rig = await makeSessionRig()
        rig.clock.now = rig.tuesday(6, 50)

        rig.session.peek()
        rig.session.tick()

        XCTAssertTrue(rig.session.isPeeking)
        XCTAssertGreaterThan(SunriseCurve.eased(0.5), BedsideSession.peekBrightness)
        XCTAssertEqual(rig.screen.brightness ?? -1, SunriseCurve.eased(0.5), accuracy: 1e-12)
    }

    func testAtAndAfterTheAlarmTimeTheSessionHoldsFullBrightnessAt5500K() async {
        let rig = await makeSessionRig()

        for time in [rig.tuesday(7, 0), rig.tuesday(7, 0, 1), rig.tuesday(7, 5)] {
            rig.clock.now = time
            rig.session.tick()

            XCTAssertEqual(rig.screen.brightness, 1.0)
            XCTAssertEqual(rig.session.frame?.kelvin, 5500)
        }
    }

    func testTheSessionStaysBlackWithNoFrameJustBeforeTheWindow() async {
        let rig = await makeSessionRig()
        rig.clock.now = rig.tuesday(6, 39, 59)

        rig.session.tick()

        XCTAssertEqual(rig.screen.brightness, 0)
        XCTAssertNil(rig.session.frame)
    }

    func testTheClockFadesOutOverTheFirstThirtySecondsOfTheRamp() async {
        let rig = await makeSessionRig()

        rig.clock.now = rig.tuesday(6, 30)
        rig.session.tick()
        XCTAssertEqual(rig.session.clockOpacity, 1)

        rig.clock.now = rig.tuesday(6, 40, 15)
        rig.session.tick()
        XCTAssertEqual(rig.session.clockOpacity, 0.5, accuracy: 1e-12)

        rig.clock.now = rig.tuesday(6, 41)
        rig.session.tick()
        XCTAssertEqual(rig.session.clockOpacity, 0)
    }

    func testControlOpacityFollowsTheFrameAndIsFortyPercentWithoutOne() async {
        let rig = await makeSessionRig()

        rig.clock.now = rig.tuesday(6, 30)
        rig.session.tick()
        XCTAssertEqual(rig.session.controlOpacity, 0.40)

        rig.clock.now = rig.tuesday(6, 50)
        rig.session.tick()
        XCTAssertEqual(rig.session.controlOpacity, 0.65, accuracy: 1e-12)
        XCTAssertEqual(rig.session.controlOpacity, rig.session.frame?.controlOpacity)

        rig.clock.now = rig.tuesday(7, 0)
        rig.session.tick()
        XCTAssertEqual(rig.session.controlOpacity, 0.90, accuracy: 1e-12)
    }
}

/// A light backend that remembers every sunrise step it was given. Steps arrive from separate tasks, so the
/// list is guarded by a lock.
private final class RecordingLight: LightControlService, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [LightCommand] = []

    var calls: [LightCommand] {
        lock.withLock { recorded }
    }

    func isAvailable() async -> Bool { true }
    func beginSunrise(duration: TimeInterval, accessoryIDs: [UUID]) async throws {}
    func cancelSunrise() async {}

    func apply(brightness: Double, kelvin: Double, accessoryIDs: [UUID]) async throws {
        // `lock()` itself is unavailable in an async method, so the scoped form is used.
        lock.withLock {
            recorded.append(LightCommand(brightness: brightness, kelvin: kelvin, accessoryIDs: accessoryIDs))
        }
    }
}

/// A light backend that always fails, to prove a broken light can never reach the screen.
private struct ThrowingLight: LightControlService {
    struct Failure: Error {}

    func isAvailable() async -> Bool { true }
    func beginSunrise(duration: TimeInterval, accessoryIDs: [UUID]) async throws {}
    func cancelSunrise() async {}
    func apply(brightness: Double, kelvin: Double, accessoryIDs: [UUID]) async throws { throw Failure() }
}

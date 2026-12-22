import BirdiCore
import BirdiShared
import Foundation
import SwiftData
import XCTest

@testable import Birdi

/// The Bedside Mode session on the fake screen: what entering saves and changes, and the one exit funnel that
/// puts everything back (BED-01, BED-02, D-08).
@MainActor
final class BedsideSessionTests: XCTestCase {
    private struct Rig {
        let screen: FakeScreen
        let defaults: UserDefaults
        let session: BedsideSession
        let exits: ExitLog
        /// What the session waits on. Nothing wakes until the test releases it.
        let gate: PeekGate
    }

    /// Collects every reason `onExit` was called with.
    @MainActor
    private final class ExitLog {
        var reasons: [BedsideExitReason] = []
    }

    private func makeRig(brightness: Double?) -> Rig {
        let screen = FakeScreen()
        screen.brightness = brightness
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let exits = ExitLog()
        let gate = PeekGate()
        let session = BedsideSession(
            alarmID: UUID(),
            fireDate: Date(timeIntervalSince1970: 1_800_000_000),
            services: nil,
            environment: BedsideEnvironment(screen: screen, sleep: { seconds in await gate.sleep(seconds) }),
            defaults: defaults,
            onExit: { reason in exits.reasons.append(reason) }
        )
        return Rig(screen: screen, defaults: defaults, session: session, exits: exits, gate: gate)
    }

    /// Waits, in short real sleeps, until `condition` holds or about two seconds have passed.
    private func settle(_ condition: @MainActor () -> Bool) async {
        var waited = 0
        while !condition(), waited < 400 {
            try? await Task.sleep(for: .milliseconds(5))
            waited += 1
        }
    }

    /// Gives a task that should do nothing time to run, so a test can show it changed nothing.
    private func letTasksRun() async {
        try? await Task.sleep(for: .milliseconds(50))
    }

    func testEnterSavesTheBrightnessDimsTheScreenAndKeepsItOn() {
        let rig = makeRig(brightness: 0.6)

        let entered = rig.session.enter()

        XCTAssertTrue(entered)
        XCTAssertTrue(rig.session.isActive)
        XCTAssertEqual(rig.defaults.object(forKey: BedsideSession.savedBrightnessKey) as? Double, 0.6)
        XCTAssertEqual(BedsideSession.savedBrightnessKey, "birdi.bedside.savedBrightness")
        XCTAssertEqual(rig.screen.brightness, 0)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
    }

    func testExitRestoresTheBrightnessExactlyAndAutoLockAndClearsTheKey() {
        for original in [0.6, 0.03] {
            let rig = makeRig(brightness: original)
            _ = rig.session.enter()

            rig.session.exit(.swipeUp)

            XCTAssertEqual(rig.screen.brightness, original, "restored with no floor")
            XCTAssertFalse(rig.screen.isIdleTimerDisabled)
            XCTAssertNil(rig.defaults.object(forKey: BedsideSession.savedBrightnessKey))
            XCTAssertFalse(rig.session.isActive)
            XCTAssertEqual(rig.exits.reasons, [.swipeUp])
        }
    }

    func testASecondExitChangesNothingAndDoesNotCallOnExitAgain() {
        let rig = makeRig(brightness: 0.6)
        _ = rig.session.enter()
        rig.session.exit(.swipeUp)
        let callsAfterFirst = rig.screen.setCalls

        rig.session.exit(.background)

        XCTAssertEqual(rig.screen.setCalls, callsAfterFirst)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertEqual(rig.exits.reasons, [.swipeUp])
    }

    func testEnterWithNoForegroundScreenRefusesAndChangesNothing() {
        let rig = makeRig(brightness: nil)

        let entered = rig.session.enter()

        XCTAssertFalse(entered)
        XCTAssertFalse(rig.session.isActive)
        XCTAssertNil(rig.defaults.object(forKey: BedsideSession.savedBrightnessKey))
        XCTAssertTrue(rig.screen.setCalls.isEmpty)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertTrue(rig.exits.reasons.isEmpty)
    }

    // MARK: I'm Up rig (D-03)

    /// A running session on the real library, scheduler and recorder over the fake engine and an in-memory
    /// store. The clock starts Monday 2026-12-21 12:00 in New York; the default alarm is 07:00 on weekdays with
    /// a 20 minute sunrise, so it next rings Tuesday 07:00 and its I'm Up window opens at 06:40.
    @MainActor
    private struct ImUpRig {
        let services: AppServices
        let screen: FakeScreen
        let clock: TestClock
        let calendar: Calendar
        let alarm: WakeAlarm
        let fireDate: Date
        let session: BedsideSession
        let exits: ExitLog
        let gate: PeekGate

        /// A time on Tuesday 2026-12-22 in New York.
        func tuesday(_ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: hour, minute: minute))!
        }

        func records() throws -> [WakeRecord] {
            try services.container.mainContext.fetch(FetchDescriptor<WakeRecord>())
        }
    }

    private func makeImUpRig(brightness: Double = 0.6) async -> ImUpRig {
        let calendar = SchedulerHarness.newCalendar()
        let clock = TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let screen = FakeScreen(brightness: brightness)
        let gate = PeekGate()
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let environment = BedsideEnvironment(screen: screen, sleep: { seconds in await gate.sleep(seconds) })
        let services = AppServices.make(
            engine: FakeAlarmEngine(authorization: .authorized),
            inMemory: true,
            defaults: defaults,
            isPad: false,
            bedsideEnvironment: environment,
            now: { clock.now },
            calendar: { calendar }
        )
        let alarm = await services.library.create(AlarmDraft.newAlarm())
        let fireDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
        let exits = ExitLog()
        let session = BedsideSession(
            alarmID: alarm.id,
            fireDate: fireDate,
            services: services,
            environment: environment,
            defaults: defaults,
            onExit: { reason in exits.reasons.append(reason) }
        )
        _ = session.enter()
        return ImUpRig(
            services: services,
            screen: screen,
            clock: clock,
            calendar: calendar,
            alarm: alarm,
            fireDate: fireDate,
            session: session,
            exits: exits,
            gate: gate
        )
    }

    // MARK: I'm Up inside the window (D-03, T-02-10)

    func testImUpIsAvailableFromTheWindowStartAndNotBefore() async {
        let rig = await makeImUpRig()

        rig.clock.now = rig.tuesday(6, 39)
        XCTAssertFalse(rig.session.isImUpAvailable)

        rig.clock.now = rig.tuesday(6, 40)
        XCTAssertTrue(rig.session.isImUpAvailable)

        rig.clock.now = rig.tuesday(7, 0)
        XCTAssertFalse(rig.session.isImUpAvailable, "the window closes when the alarm rings")
    }

    func testImUpIsNeverAvailableWithoutServicesOrAnAlarm() {
        let rig = makeRig(brightness: 0.6)

        XCTAssertFalse(rig.session.isImUpAvailable, "a session with no services has no alarm to turn off")
        XCTAssertEqual(rig.session.controlOpacity, 0.40)
    }

    func testARevealOutsideTheWindowDoesNothing() async {
        let rig = await makeImUpRig()
        rig.clock.now = rig.tuesday(6, 30)

        rig.session.revealImUp()

        XCTAssertFalse(rig.session.isImUpRevealed)
    }

    func testTheRevealHidesItselfAfterTheSameWaitAsAPeekAndANewerRevealKeepsItOn() async {
        let rig = await makeImUpRig()
        rig.clock.now = rig.tuesday(6, 45)

        rig.session.revealImUp()
        XCTAssertTrue(rig.session.isImUpRevealed)
        await settle { rig.gate.requests.count == 1 }
        XCTAssertEqual(rig.gate.requests, [BedsideSession.peekSeconds])
        rig.session.revealImUp()
        await settle { rig.gate.requests.count == 2 }

        rig.gate.release(0)
        await letTasksRun()
        XCTAssertTrue(rig.session.isImUpRevealed, "the first wait ended, but a newer reveal is still running")

        rig.gate.release(1)
        await settle { !rig.session.isImUpRevealed }
        XCTAssertFalse(rig.session.isImUpRevealed)
    }

    func testImUpInsideTheWindowStoresTheEarlyDismissalExitsAndRestoresTheScreen() async throws {
        let rig = await makeImUpRig(brightness: 0.6)
        rig.clock.now = rig.tuesday(6, 45)
        rig.session.revealImUp()
        XCTAssertTrue(rig.session.isImUpRevealed)

        await rig.session.imUp()

        let records = try rig.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.alarmID, rig.alarm.id)
        XCTAssertEqual(records.first?.scheduledTime, rig.fireDate)
        XCTAssertEqual(records.first?.dismissedEarly, true)
        XCTAssertEqual(rig.exits.reasons, [.imUp])
        XCTAssertFalse(rig.session.isActive)
        XCTAssertEqual(rig.screen.brightness, 0.6, "the screen is given back exactly")
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
    }

    func testImUpThroughTheCoordinatorClearsTheRouteAndTheSession() async throws {
        let rig = await makeImUpRig(brightness: 0.6)
        rig.session.exit(.swipeUp)
        let coordinator = rig.services.bedside!
        XCTAssertTrue(coordinator.start(alarmID: rig.alarm.id, fireDate: rig.fireDate))
        let session = try XCTUnwrap(coordinator.session)
        rig.clock.now = rig.tuesday(6, 45)

        await session.imUp()

        XCTAssertNil(coordinator.route)
        XCTAssertNil(coordinator.session)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertEqual(try rig.records().first?.dismissedEarly, true)
    }

    func testImUpOutsideTheWindowChangesNothingAndTheSessionStaysActive() async throws {
        let rig = await makeImUpRig(brightness: 0.6)
        rig.clock.now = rig.tuesday(6, 30)

        await rig.session.imUp()

        XCTAssertTrue(try rig.records().isEmpty)
        XCTAssertTrue(rig.session.isActive)
        XCTAssertTrue(rig.exits.reasons.isEmpty)
        XCTAssertEqual(rig.screen.brightness, 0)
        XCTAssertFalse(rig.session.isEndingByUser, "a refused I'm Up must not leave the flag set")
    }

    // MARK: Peek (D-06, BED-01)

    func testAPeekBrightensTheScreenForFiveSecondsAndThenReturnsToBlack() async {
        let rig = makeRig(brightness: 0.6)
        _ = rig.session.enter()

        rig.session.peek()

        XCTAssertTrue(rig.session.isPeeking)
        XCTAssertEqual(rig.screen.brightness, BedsideSession.peekBrightness)
        XCTAssertEqual(BedsideSession.peekBrightness, 0.10)
        await settle { rig.gate.requests.count == 1 }
        XCTAssertEqual(rig.gate.requests, [5.3], "0.3 s fade in plus the 5 s hold")

        rig.gate.release(0)
        await settle { !rig.session.isPeeking }

        XCTAssertFalse(rig.session.isPeeking)
        XCTAssertEqual(rig.screen.brightness, 0)
        XCTAssertEqual(rig.session.isActive, true)
    }

    func testASecondPeekExtendsTheFirstAndOnlyTheLastEndsIt() async {
        let rig = makeRig(brightness: 0.6)
        _ = rig.session.enter()
        rig.session.peek()
        rig.session.peek()
        await settle { rig.gate.requests.count == 2 }

        rig.gate.release(0)
        await letTasksRun()

        XCTAssertTrue(rig.session.isPeeking, "the first wait ended, but a newer peek is still running")
        XCTAssertEqual(rig.screen.brightness, BedsideSession.peekBrightness)

        rig.gate.release(1)
        await settle { !rig.session.isPeeking }

        XCTAssertFalse(rig.session.isPeeking)
        XCTAssertEqual(rig.screen.brightness, 0)
    }

    func testAPeekAfterExitDoesNothing() {
        let rig = makeRig(brightness: 0.6)
        _ = rig.session.enter()
        rig.session.exit(.swipeUp)
        let callsAfterExit = rig.screen.setCalls

        rig.session.peek()

        XCTAssertFalse(rig.session.isPeeking)
        XCTAssertEqual(rig.screen.setCalls, callsAfterExit)
        XCTAssertEqual(rig.screen.brightness, 0.6)
    }

    func testAPeekThatEndsAfterExitNeverTouchesTheRestoredBrightness() async {
        let rig = makeRig(brightness: 0.6)
        _ = rig.session.enter()
        rig.session.peek()
        await settle { rig.gate.requests.count == 1 }
        rig.session.exit(.swipeUp)
        let callsAfterExit = rig.screen.setCalls

        rig.gate.release(0)
        await letTasksRun()

        XCTAssertEqual(rig.screen.setCalls, callsAfterExit, "a late peek end must not write brightness")
        XCTAssertEqual(rig.screen.brightness, 0.6)
    }
}

/// A sleeper the test controls. `sleep` records how long it was asked to wait and parks until `release`.
@MainActor
private final class PeekGate {
    private(set) var requests: [TimeInterval] = []
    private var parked: [CheckedContinuation<Void, Never>] = []

    func sleep(_ seconds: TimeInterval) async {
        requests.append(seconds)
        await withCheckedContinuation { continuation in
            parked.append(continuation)
        }
    }

    /// Wakes the `index`th sleep (in the order they started), once.
    func release(_ index: Int) {
        guard parked.indices.contains(index) else { return }
        parked[index].resume()
    }
}

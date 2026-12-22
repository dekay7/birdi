import Foundation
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

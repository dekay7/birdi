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
        let session = BedsideSession(
            alarmID: UUID(),
            fireDate: Date(timeIntervalSince1970: 1_800_000_000),
            services: nil,
            environment: .fake(screen: screen),
            defaults: defaults,
            onExit: { reason in exits.reasons.append(reason) }
        )
        return Rig(screen: screen, defaults: defaults, session: session, exits: exits)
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
}

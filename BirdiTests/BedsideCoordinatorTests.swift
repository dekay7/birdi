import SwiftUI
import XCTest

@testable import Birdi

/// Starting and ending Bedside Mode through the coordinator, on the fake screen: the scene phases that end it
/// or leave it running, and the brightness a killed run left behind (BED-01, BED-02, D-08).
@MainActor
final class BedsideCoordinatorTests: XCTestCase {
    @MainActor
    private struct Rig {
        let services: AppServices
        let screen: FakeScreen
        let defaults: UserDefaults

        var coordinator: BedsideCoordinator { services.bedside }
        var savedBrightness: Double? {
            defaults.object(forKey: BedsideSession.savedBrightnessKey) as? Double
        }
    }

    private func makeRig(brightness: Double? = 0.6) -> Rig {
        let screen = FakeScreen(brightness: brightness)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let services = AppServices.make(
            engine: FakeAlarmEngine(),
            inMemory: true,
            defaults: defaults,
            isPad: false,
            bedsideEnvironment: .fake(screen: screen)
        )
        return Rig(services: services, screen: screen, defaults: defaults)
    }

    private func start(_ rig: Rig) -> Bool {
        rig.coordinator.start(alarmID: UUID(), fireDate: Date(timeIntervalSince1970: 1_800_000_000))
    }

    func testStartEntersAtOnceAndSwipeUpGivesTheScreenBack() {
        let rig = makeRig(brightness: 0.6)

        XCTAssertTrue(start(rig))
        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertNotNil(rig.coordinator.session)
        XCTAssertEqual(rig.screen.brightness, 0)

        rig.coordinator.exitBedside(.swipeUp)

        XCTAssertNil(rig.coordinator.route)
        XCTAssertNil(rig.coordinator.session)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertNil(rig.savedBrightness)
    }

    func testTheBackgroundEndsBedsideModeAndRestoresTheScreen() {
        let rig = makeRig(brightness: 0.6)
        XCTAssertTrue(start(rig))

        rig.coordinator.handleScenePhase(.background)

        XCTAssertNil(rig.coordinator.route)
        XCTAssertNil(rig.coordinator.session)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertNil(rig.savedBrightness)
    }

    func testAnInactiveSceneKeepsBedsideModeRunning() {
        let rig = makeRig(brightness: 0.6)
        XCTAssertTrue(start(rig))

        rig.coordinator.handleScenePhase(.inactive)

        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertEqual(rig.coordinator.session?.isActive, true)
        XCTAssertEqual(rig.screen.brightness, 0)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.savedBrightness, 0.6)
    }

    func testTheSceneBecomingActiveRestoresABrightnessAKilledRunLeftBehind() {
        let rig = makeRig(brightness: 0)
        rig.defaults.set(0.7, forKey: BedsideSession.savedBrightnessKey)

        rig.coordinator.handleScenePhase(.active)

        XCTAssertEqual(rig.screen.brightness, 0.7)
        XCTAssertNil(rig.savedBrightness)
    }

    func testTheSceneBecomingActiveLeavesTheSavedBrightnessOfARunningSessionAlone() {
        let rig = makeRig(brightness: 0.6)
        XCTAssertTrue(start(rig))

        rig.coordinator.handleScenePhase(.active)

        XCTAssertEqual(rig.savedBrightness, 0.6)
        XCTAssertEqual(rig.screen.brightness, 0)
        XCTAssertEqual(rig.coordinator.session?.isActive, true)
    }

    func testRecoveryAtLaunchRestoresALeftoverBrightnessAndClearsTheKey() {
        let rig = makeRig(brightness: 0)
        rig.defaults.set(0.7, forKey: BedsideSession.savedBrightnessKey)

        rig.coordinator.recoverIfNeeded()

        XCTAssertEqual(rig.screen.brightness, 0.7)
        XCTAssertNil(rig.savedBrightness)
    }

    func testRecoveryWithNothingLeftBehindChangesNothing() {
        let rig = makeRig(brightness: 0.4)

        rig.coordinator.recoverIfNeeded()

        XCTAssertEqual(rig.screen.brightness, 0.4)
        XCTAssertTrue(rig.screen.setCalls.isEmpty)
    }
}

import BirdiCore
import SwiftUI
import UIKit
import XCTest

@testable import Birdi

/// The challenge in the Active Alarm window, on the simulator's screen (HS-02). The window says what it shows in
/// its `accessibilityValue`.
@MainActor
final class ChallengeWindowTests: XCTestCase {
    private struct HomeWithSheet: View {
        var body: some View {
            Color.gray.sheet(isPresented: .constant(true)) { AlarmEditorView(mode: .create) }
        }
    }

    private static var timeout: Duration { .seconds(15) }

    private var scene: UIWindowScene!

    /// Puts Home, with the editor open, on screen with the Active Alarm presenter.
    private func showHome(_ rig: ChallengeRig) async throws -> UIWindow {
        scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first,
            "the simulator has no window scene")
        let scene: UIWindowScene = scene
        let previousKey = scene.windows.first { $0.isKeyWindow }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(
            rootView:
                HomeWithSheet()
                .activeAlarmWindow(rig.bedside)
                .environment(rig.services)
                .modelContainer(rig.services.container))
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in
            window.rootViewController?.dismiss(animated: false)
            window.isHidden = true
            window.rootViewController = nil
            window.windowScene = nil
            for left in scene.windows where left.accessibilityIdentifier == ActiveAlarmWindow.identifier {
                left.isHidden = true
                left.windowScene = nil
            }
            previousKey?.makeKey()
        }
        let presented = await waitUntil(timeout: Self.timeout) {
            guard let sheet = window.rootViewController?.presentedViewController else { return false }
            return sheet.viewIfLoaded?.window != nil && !sheet.isBeingPresented
        }
        XCTAssertTrue(presented, "the editor was not presented")
        return window
    }

    private var alarmWindows: [UIWindow] {
        scene.windows.filter { $0.accessibilityIdentifier == ActiveAlarmWindow.identifier && !$0.isHidden }
    }

    /// The Active Alarm window once it shows `content`.
    private func alarmWindow(
        showing content: String, file: StaticString = #filePath, line: UInt = #line
    ) async throws -> UIWindow {
        let shown = await waitUntil(timeout: Self.timeout) {
            self.alarmWindows.first?.accessibilityValue == content
        }
        XCTAssertTrue(shown, "the window does not show \(content)", file: file, line: line)
        XCTAssertEqual(alarmWindows.count, 1, file: file, line: line)
        return try XCTUnwrap(alarmWindows.first, file: file, line: line)
    }

    /// A rig whose Shake challenge reads `source`.
    private func shakeRig(_ source: FakeShakeSource) -> ChallengeRig {
        var environment = ChallengeEnvironment()
        environment.makeShakeSource = { source }
        return ChallengeRig(environment: environment)
    }

    /// Home on screen, a ringing alarm of `type`, and its challenge started.
    private func startChallenge(_ rig: ChallengeRig, type: ChallengeType) async throws {
        try await rig.create(type: type)
        _ = try await showHome(rig)
        try await rig.ring(.primary)
        _ = try await alarmWindow(showing: "startChallenge")
        rig.challenges.startChallenge()
        _ = try await alarmWindow(showing: "challenge")
    }

    private func wait(
        _ what: String, file: StaticString = #filePath, line: UInt = #line, until condition: @MainActor () -> Bool
    ) async {
        let done = await waitUntil(timeout: Self.timeout, condition)
        XCTAssertTrue(done, what, file: file, line: line)
    }

    // MARK: Shake and the moving button

    func testShakesRaiseTheCountOneByOneWhileTheScreenShows() async throws {
        let source = FakeShakeSource()
        let rig = shakeRig(source)
        try await startChallenge(rig, type: .shake)
        await wait("the source did not start") { source.isRunning }

        for count in 1...3 {
            source.emitShakes(1)
            XCTAssertEqual(rig.shown?.progress, count)
        }

        rig.challenges.handleScenePhase(.background)
        await wait("the source runs off screen") { !source.isRunning }
        rig.challenges.handleScenePhase(.active)
        await wait("the source did not start again") { source.isRunning }
        rig.challenges.switchToTap(.escapeHatch)
        await wait("the source runs for another type") { !source.isRunning }
    }

    func testShakeToUndoIsOffOnlyWhileShakeShows() async throws {
        let before = UIApplication.shared.applicationSupportsShakeToEdit
        UIApplication.shared.applicationSupportsShakeToEdit = true
        addTeardownBlock { @MainActor in UIApplication.shared.applicationSupportsShakeToEdit = before }
        let rig = shakeRig(FakeShakeSource())
        try await startChallenge(rig, type: .shake)
        await wait("Shake to Undo stayed on") { !UIApplication.shared.applicationSupportsShakeToEdit }

        rig.challenges.attempt(adding: 50)

        await wait("Shake to Undo was not restored") { UIApplication.shared.applicationSupportsShakeToEdit }
    }

    func testTheMovingButtonFollowsTheSeedAndTheCount() {
        let field = CGSize(width: 342, height: 320)
        var expected = TapChallenge.next(after: nil, index: 0, seed: 7, fieldWidth: 342, fieldHeight: 320)
        let first = expected
        XCTAssertEqual(TapChallengeView.position(count: 0, seed: 7, field: field), first)
        for count in 1...12 {
            expected = TapChallenge.next(after: expected, index: count, seed: 7, fieldWidth: 342, fieldHeight: 320)
            XCTAssertEqual(TapChallengeView.position(count: count, seed: 7, field: field), expected, "\(count)")
        }
        // After a relaunch at 12 the button is not back at its first spot.
        XCTAssertNotEqual(expected, first)
    }

    // MARK: Ring to the end

    func testTheChallengeReplacesTheRingingScreenInTheSameWindow() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        let home = try await showHome(rig)
        let editor = home.rootViewController?.presentedViewController

        try await rig.ring(.primary)
        let window = try await alarmWindow(showing: "startChallenge")
        let controller = window.rootViewController

        rig.challenges.startChallenge()

        let challenge = try await alarmWindow(showing: "challenge")
        XCTAssertTrue(challenge === window)
        XCTAssertTrue(challenge.rootViewController === controller)
        XCTAssertTrue(home.rootViewController?.presentedViewController === editor, "the editor stays open")
    }

    func testANewBackupDoesNotResetTheChallengeScreen() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        _ = try await showHome(rig)
        try await rig.ring(.primary)
        _ = try await alarmWindow(showing: "startChallenge")
        rig.challenges.startChallenge()
        let window = try await alarmWindow(showing: "challenge")
        let controller = window.rootViewController

        try await rig.ring(.backup, 2)

        let after = try await alarmWindow(showing: "challenge")
        XCTAssertTrue(after === window)
        XCTAssertTrue(after.rootViewController === controller)
    }

    func testTheAlertButtonOpensTheChallengeWithoutAFade() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        _ = try await showHome(rig)
        await rig.pass(to: rig.t(3))

        rig.launch.requested(UUID().uuidString)
        rig.challenges.evaluate()

        let window = try await alarmWindow(showing: "challenge")
        XCTAssertEqual(window.alpha, 1)
        XCTAssertEqual(window.layer.animationKeys() ?? [], [], "it must not fade in over Home")
    }

    func testReachingTheTargetAndClosingLeavesNoWindow() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        _ = try await showHome(rig)
        try await rig.ring(.primary)
        _ = try await alarmWindow(showing: "startChallenge")
        rig.challenges.startChallenge()
        _ = try await alarmWindow(showing: "challenge")

        rig.challenges.attempt(adding: 50)
        rig.challenges.closeResult()

        let gone = await waitUntil(timeout: Self.timeout) { self.alarmWindows.isEmpty }
        XCTAssertTrue(gone)
        XCTAssertNil(rig.bedside.route)
    }

    func testAnOrdinaryAlarmStillShowsSlideToWake() async throws {
        let rig = ChallengeRig()
        try await rig.create(heavy: false)
        _ = try await showHome(rig)

        try await rig.ring(.primary)

        _ = try await alarmWindow(showing: "slideToWake")
    }

    func testStartChallengeAfterTheDeadlineStopsTheRing() async throws {
        let rig = ChallengeRig()
        try await rig.create()
        let id = try await rig.ring(.primary)
        rig.clock.now = rig.t(31)

        await rig.bedside.startChallenge()

        XCTAssertEqual(rig.engine.stoppedIDs, [id])
        XCTAssertNil(rig.bedside.route)
    }
}

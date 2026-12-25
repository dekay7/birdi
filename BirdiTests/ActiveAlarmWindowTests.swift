import BirdiCore
import SwiftUI
import UIKit
import XCTest

@testable import Birdi

/// The Active Alarm with real sheets and real windows on the simulator's screen (ACT-04, G-02-20). The route
/// alone says nothing about what is visible, so these tests look at what UIKit has presented.
@MainActor
final class ActiveAlarmWindowTests: XCTestCase {
    @MainActor
    private struct Rig {
        let services: AppServices
        let screen: FakeScreen
        let engine: FakeAlarmEngine
        let clock: TestClock
        let calendar: Calendar

        /// 07:00 on Tuesday 2026-12-22, the first time the default alarm rings after the rig's clock.
        var tuesday7: Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
        }

        var coordinator: BedsideCoordinator { services.bedside }
    }

    /// A screen with one sheet open from the start, standing for Alarms Home.
    private struct HomeWithSheet<Sheet: View>: View {
        @ViewBuilder let sheet: () -> Sheet

        var body: some View {
            Color.gray.sheet(isPresented: .constant(true)) { sheet() }
        }
    }

    /// A CI simulator can take a while to finish a presentation.
    private static var presentationTimeout: Duration { .seconds(15) }

    private func makeRig() -> Rig {
        let screen = FakeScreen(brightness: 0.6)
        // Monday 2026-12-21 12:00 in New York, so the default alarm's next occurrence is Tuesday 07:00.
        let calendar = SchedulerHarness.newCalendar()
        let clock = TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let engine = FakeAlarmEngine()
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!,
            isPad: false,
            bedsideEnvironment: .fake(screen: screen),
            now: { clock.now },
            calendar: { calendar }
        )
        return Rig(services: services, screen: screen, engine: engine, clock: clock, calendar: calendar)
    }

    /// Saves and schedules the default alarm, follows AlarmKit, and returns the Tuesday 07:00 primary.
    private func scheduleAndObserve(_ rig: Rig) async throws -> ScheduledOccurrence {
        await rig.services.library.create(AlarmDraft.newAlarm())
        await rig.services.scheduler.resyncAll(reason: .launch)
        rig.services.scheduler.liveAlarmDebounce = .seconds(60)
        rig.services.scheduler.startObserving()
        addTeardownBlock { @MainActor in rig.services.scheduler.stopObserving() }
        await Task.yield()
        return try XCTUnwrap(
            rig.services.scheduler.scheduledEntries().first {
                $0.occurrence.kind == .primary && $0.occurrence.fireDate == rig.tuesday7
            }
        )
    }

    private func ring(_ rig: Rig, _ entry: ScheduledOccurrence) async {
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
    }

    /// Stops the ring the way AlarmKit's banner does: the alarm leaves the live set.
    private func stopInAlarmKit(_ rig: Rig, _ entry: ScheduledOccurrence) async {
        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
    }

    /// Puts `content` in its own window on the simulator's scene, over the test host's window.
    private func showOnScreen(_ content: some View, rig: Rig) throws -> UIWindow {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first,
            "the simulator has no window scene"
        )
        let previousKey = scene.windows.first { $0.isKeyWindow }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(
            rootView:
                content
                .environment(rig.services)
                .modelContainer(rig.services.container)
        )
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in
            window.rootViewController?.dismiss(animated: false)
            window.isHidden = true
            window.rootViewController = nil
            window.windowScene = nil
            for left in Self.activeAlarmWindows(on: scene) {
                left.isHidden = true
                left.windowScene = nil
            }
            previousKey?.makeKey()
        }
        return window
    }

    /// The Active Alarm windows that are visible on the scene.
    private static func activeAlarmWindows(on scene: UIWindowScene) -> [UIWindow] {
        scene.windows.filter { $0.accessibilityIdentifier == ActiveAlarmWindow.identifier && !$0.isHidden }
    }

    /// The controller `window` presents, once its presentation has finished.
    private func presented(in window: UIWindow) async throws -> UIViewController {
        let done = await waitUntil(timeout: Self.presentationTimeout) {
            guard let presented = window.rootViewController?.presentedViewController else { return false }
            return presented.viewIfLoaded?.window != nil && !presented.isBeingPresented
        }
        XCTAssertTrue(done, "nothing was presented over the test screen")
        return try XCTUnwrap(window.rootViewController?.presentedViewController)
    }

    private func assertStillPresented(
        _ controller: UIViewController, in window: UIWindow, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            window.rootViewController?.presentedViewController === controller, "the sheet was replaced or closed",
            file: file, line: line)
        XCTAssertFalse(controller.isBeingDismissed, "the sheet is closing", file: file, line: line)
        XCTAssertNotNil(controller.viewIfLoaded?.window, "the sheet left the screen", file: file, line: line)
    }

    /// Rings the default alarm while `sheet` is open, then stops it in AlarmKit.
    private func assertTheActiveAlarmShowsAbove(
        _ sheet: @escaping () -> some View, rig: Rig, file: StaticString = #filePath, line: UInt = #line
    ) async throws {
        let entry = try await scheduleAndObserve(rig)
        let window = try showOnScreen(
            HomeWithSheet(sheet: sheet).activeAlarmWindow(rig.services.bedside), rig: rig)
        let scene = try XCTUnwrap(window.windowScene)
        let openSheet = try await presented(in: window)
        XCTAssertTrue(Self.activeAlarmWindows(on: scene).isEmpty, "nothing is ringing yet", file: file, line: line)

        await ring(rig, entry)

        let shown = await waitUntil(timeout: Self.presentationTimeout) {
            !Self.activeAlarmWindows(on: scene).isEmpty
        }
        XCTAssertTrue(shown, "the Active Alarm window did not appear", file: file, line: line)
        let alarmWindow = try XCTUnwrap(Self.activeAlarmWindows(on: scene).first, file: file, line: line)
        XCTAssertEqual(Self.activeAlarmWindows(on: scene).count, 1, file: file, line: line)
        XCTAssertGreaterThan(alarmWindow.windowLevel, window.windowLevel, file: file, line: line)
        XCTAssertGreaterThan(alarmWindow.windowLevel, .alert, file: file, line: line)
        assertStillPresented(openSheet, in: window, file: file, line: line)

        await stopInAlarmKit(rig, entry)

        let gone = await waitUntil(timeout: Self.presentationTimeout) {
            Self.activeAlarmWindows(on: scene).isEmpty
        }
        XCTAssertTrue(gone, "the Active Alarm stayed after the ring ended", file: file, line: line)
        assertStillPresented(openSheet, in: window, file: file, line: line)
    }

    func testTheActiveAlarmShowsAboveAnOpenAlarmEditorAndLeavesItOpen() async throws {
        let rig = makeRig()
        try await assertTheActiveAlarmShowsAbove({ AlarmEditorView(mode: .create) }, rig: rig)
    }

    func testTheActiveAlarmShowsAboveOpenSettings() async throws {
        let rig = makeRig()
        try await assertTheActiveAlarmShowsAbove({ SettingsView() }, rig: rig)
    }

    func testARingInBedsideModeShowsTheActiveAlarmAboveTheBedsideCover() async throws {
        let rig = makeRig()
        let entry = try await scheduleAndObserve(rig)
        let window = try showOnScreen(
            Color.gray.bedsideCover(rig.services.bedside).activeAlarmWindow(rig.services.bedside), rig: rig)
        let scene = try XCTUnwrap(window.windowScene)
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        let cover = try await presented(in: window)

        await ring(rig, entry)

        let shown = await waitUntil(timeout: Self.presentationTimeout) {
            !Self.activeAlarmWindows(on: scene).isEmpty
        }
        XCTAssertTrue(shown, "the Active Alarm window did not appear")
        let alarmWindow = try XCTUnwrap(Self.activeAlarmWindows(on: scene).first)
        XCTAssertGreaterThan(alarmWindow.windowLevel, window.windowLevel)
        assertStillPresented(cover, in: window)

        await rig.coordinator.slideToWake()

        let gone = await waitUntil(timeout: Self.presentationTimeout) {
            Self.activeAlarmWindows(on: scene).isEmpty && window.rootViewController?.presentedViewController == nil
        }
        XCTAssertTrue(gone, "the Active Alarm or the Bedside cover stayed after the slide")
        XCTAssertEqual(rig.engine.stoppedIDs, [entry.alarmKitID])
        XCTAssertEqual(rig.screen.brightness, 0.6)
    }
}

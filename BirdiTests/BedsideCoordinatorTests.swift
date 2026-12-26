import BirdiCore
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
        let engine: FakeAlarmEngine
        let clock: TestClock
        let calendar: Calendar
        let calls: FakeCalls

        /// 07:00 on Tuesday 2026-12-22, the first time the default alarm rings after the rig's clock.
        var tuesday7: Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
        }

        var coordinator: BedsideCoordinator { services.bedside }
        var savedBrightness: Double? {
            defaults.object(forKey: BedsideSession.savedBrightnessKey) as? Double
        }

        /// The person swipes home or switches apps. The screen is no longer Birdi's to write when the scene
        /// phases arrive.
        func leave() {
            screen.isForeground = false
            coordinator.handleScenePhase(.inactive)
            coordinator.handleScenePhase(.background)
        }

        /// The person opens Birdi again.
        func comeBack() {
            coordinator.handleScenePhase(.inactive)
            screen.isForeground = true
            coordinator.handleScenePhase(.active)
        }
    }

    /// `defaults` from an earlier rig stands for the same phone after a relaunch.
    private func makeRig(
        brightness: Double? = 0.6, notifier: FakeWakeUpCheckNotifier? = nil, defaults: UserDefaults? = nil
    ) -> Rig {
        let screen = FakeScreen(brightness: brightness)
        let defaults = defaults ?? UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        // Monday 2026-12-21 12:00 in New York, like the scheduler harness, so the default alarm's next
        // occurrence is Tuesday 07:00.
        let calendar = SchedulerHarness.newCalendar()
        let clock = TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let engine = FakeAlarmEngine()
        let calls = FakeCalls()
        var environment = BedsideEnvironment.fake(screen: screen)
        environment.calls = calls
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: defaults,
            isPad: false,
            wakeUpNotifier: notifier,
            bedsideEnvironment: environment,
            now: { clock.now },
            calendar: { calendar }
        )
        return Rig(
            services: services, screen: screen, defaults: defaults, engine: engine, clock: clock, calendar: calendar,
            calls: calls)
    }

    /// Saves the default alarm, schedules it, follows AlarmKit with a long debounce (so no resync re-creates
    /// what a test removes), and returns the Tuesday 07:00 primary the Bedside session will watch.
    private func scheduleAndObserve(
        _ rig: Rig, label: String = "", preAlarmSoundID: String? = AudioConfig().preAlarmSoundID
    ) async throws -> ScheduledOccurrence {
        var draft = AlarmDraft.newAlarm()
        draft.label = label
        draft.audio.preAlarmSoundID = preAlarmSoundID
        await rig.services.library.create(draft)
        await rig.services.scheduler.resyncAll(reason: .launch)
        rig.services.scheduler.liveAlarmDebounce = .seconds(60)
        rig.services.scheduler.startObserving()
        await Task.yield()
        return try XCTUnwrap(
            rig.services.scheduler.scheduledEntries().first {
                $0.occurrence.kind == .primary && $0.occurrence.fireDate == rig.tuesday7
            }
        )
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

    func testAutoLockStaysOffWhenBedsideEndsUnderAChallenge() async throws {
        let rig = ChallengeRig()
        let alarm = try await rig.create()
        rig.challenges.handleScenePhase(.active)
        XCTAssertTrue(rig.bedside.start(alarmID: alarm.id, fireDate: rig.t()))
        try await rig.ring(.primary)
        rig.challenges.startChallenge()

        rig.bedside.exitBedside(.lowBattery)

        XCTAssertNil(rig.bedside.session)
        XCTAssertEqual(rig.bedside.route, .challenge)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
    }

    func testLeavingBirdiSuspendsBedsideModeAndReturningResumesIt() {
        let rig = makeRig(brightness: 0.6)
        XCTAssertTrue(start(rig))

        rig.leave()

        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.screen.setCalls.last, 0.6, "the restore is still tried")
        XCTAssertEqual(rig.screen.deviceBrightness, 0, "a write off the foreground does not reach the screen")
        XCTAssertEqual(rig.savedBrightness, 0.6, "kept until a restore is confirmed")

        rig.comeBack()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        rig.coordinator.exitBedside(.swipeUp)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testAnAlarmStoppedWhileTheSceneIsInactiveRestoresTheBrightnessAtTheNextActive() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let began = await waitUntil { rig.coordinator.ringingAlarmID == entry.alarmKitID }
        XCTAssertTrue(began, "the ring was not noticed")

        // AlarmKit's banner takes the foreground, and Stop is tapped on it.
        rig.screen.isForeground = false
        rig.coordinator.handleScenePhase(.inactive)
        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let closed = await waitUntil { rig.coordinator.session == nil }
        XCTAssertTrue(closed, "Bedside Mode stayed on after the alarm stopped")
        XCTAssertEqual(rig.savedBrightness, 0.6)

        rig.screen.isForeground = true
        rig.coordinator.handleScenePhase(.active)

        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testARunKilledAfterGoingToTheBackgroundRestoresTheBrightnessAfterARelaunch() {
        let first = makeRig(brightness: 0.6)
        XCTAssertTrue(start(first))
        first.leave()

        // iOS kills Birdi. The next launch has the same defaults and a screen that is still dark.
        let next = makeRig(brightness: 0, defaults: first.defaults)
        next.screen.isForeground = false
        next.coordinator.recoverIfNeeded()

        XCTAssertEqual(next.screen.deviceBrightness, 0)
        XCTAssertEqual(next.savedBrightness, 0.6, "no foreground screen yet, so the value is kept")

        next.screen.isForeground = true
        next.coordinator.handleScenePhase(.active)

        XCTAssertEqual(next.screen.deviceBrightness, 0.6)
        XCTAssertNil(next.savedBrightness)
    }

    func testAnInactiveSceneKeepsBedsideModeRunning() {
        let rig = makeRig(brightness: 0.6)
        XCTAssertTrue(start(rig))

        rig.screen.isForeground = false
        rig.coordinator.handleScenePhase(.inactive)

        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertEqual(rig.coordinator.session?.isActive, true)
        XCTAssertEqual(rig.screen.setCalls.last, 0.6, "the brightness is given back")
        XCTAssertEqual(rig.screen.deviceBrightness, 0, "this screen drops a write off the foreground")
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.savedBrightness, 0.6)

        let calls = rig.screen.setCalls
        rig.coordinator.session?.peek()
        XCTAssertEqual(rig.screen.setCalls, calls, "a peek off the foreground writes nothing")
    }

    func testLeavingTheActiveStateGivesTheBrightnessBackAndReturningDimsAgain() {
        let rig = makeRig(brightness: 0.6)
        XCTAssertTrue(start(rig))

        rig.screen.isForeground = false
        rig.screen.takesInactiveWrites = true
        rig.coordinator.handleScenePhase(.inactive)

        XCTAssertEqual(rig.screen.deviceBrightness, 0.6, "the brightness is back before the background")
        XCTAssertEqual(rig.coordinator.session?.isActive, true)
        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.savedBrightness, 0.6)

        rig.screen.isForeground = true
        rig.coordinator.handleScenePhase(.active)

        XCTAssertEqual(rig.screen.deviceBrightness, 0)
        XCTAssertEqual(rig.savedBrightness, 0.6)

        rig.coordinator.exitBedside(.swipeUp)

        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testLeavingDuringACallGivesTheBrightnessBackBeforeTheBackground() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        // Halfway through the 20 minute sunrise.
        rig.clock.now = rig.tuesday7.addingTimeInterval(-600)
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.coordinator.session?.tick()
        rig.calls.hasActiveCall = true

        rig.screen.isForeground = false
        rig.screen.takesInactiveWrites = true
        rig.coordinator.handleScenePhase(.inactive)

        XCTAssertEqual(rig.screen.deviceBrightness, 0.6, "the brightness is back before the background")

        rig.screen.takesInactiveWrites = false
        rig.coordinator.handleScenePhase(.background)

        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)

        rig.comeBack()

        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(0.5), accuracy: 1e-9)

        rig.coordinator.exitBedside(.swipeUp)

        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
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

    // MARK: A phone call (D-24)

    func testACallBeforeTheSunriseWindowSuspendsBedsideModeAndReturningResumesIt() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        // 02:00, hours before the window opens at 06:40.
        rig.clock.now = rig.tuesday7.addingTimeInterval(-5 * 3600)
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))

        rig.calls.hasActiveCall = true
        rig.leave()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.savedBrightness, 0.6)
        XCTAssertNil(rig.coordinator.notice)

        // Back in Birdi with the call still going.
        rig.comeBack()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.screen.deviceBrightness, 0)

        rig.clock.now = rig.tuesday7.addingTimeInterval(-600)
        rig.coordinator.session?.tick()

        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(0.5), accuracy: 1e-9)

        rig.coordinator.exitBedside(.swipeUp)

        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testACallOnAnAlarmWithNoPreAlarmSoundSuspendsBedsideMode() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig, preAlarmSoundID: nil)
        defer { rig.services.scheduler.stopObserving() }
        rig.clock.now = rig.tuesday7.addingTimeInterval(-900)
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.coordinator.session?.tick()

        rig.calls.hasActiveCall = true
        rig.leave()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertEqual(rig.coordinator.route, .bedside)

        rig.clock.now = rig.tuesday7.addingTimeInterval(-600)
        rig.comeBack()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(0.5), accuracy: 1e-9)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testACallThatEndsWhileBirdiIsAwayStillResumesBedsideMode() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.calls.hasActiveCall = true
        rig.leave()

        // The call ends, and the background phase arrives once more.
        rig.calls.hasActiveCall = false
        let calls = rig.screen.setCalls
        rig.coordinator.handleScenePhase(.background)

        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertEqual(rig.screen.setCalls, calls)
        XCTAssertEqual(rig.savedBrightness, 0.6)

        rig.clock.now = rig.tuesday7.addingTimeInterval(-600)
        rig.comeBack()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testReturningFromACallAtTheAlarmTimeEndsBedsideMode() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.calls.hasActiveCall = true
        rig.leave()

        rig.clock.now = rig.tuesday7
        rig.comeBack()

        XCTAssertNil(rig.coordinator.session)
        XCTAssertNil(rig.coordinator.route)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertNil(rig.savedBrightness)
    }

    func testLeavingBirdiAfterTheCallIsOverStillResumesBedsideMode() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.calls.hasActiveCall = true
        rig.leave()
        rig.comeBack()
        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)

        rig.calls.hasActiveCall = false
        rig.leave()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertEqual(rig.coordinator.route, .bedside)

        rig.clock.now = rig.tuesday7.addingTimeInterval(-600)
        rig.comeBack()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        rig.coordinator.exitBedside(.swipeUp)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    // MARK: The tick and the lent brightness (D-23, D-24)

    func testATickWhileTheSceneIsInactiveLeavesTheBrightnessAlone() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        rig.clock.now = rig.tuesday7.addingTimeInterval(-600)
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.coordinator.session?.tick()
        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(0.5), accuracy: 1e-9)

        // The scene phase can arrive while the screen still counts as foreground.
        rig.coordinator.handleScenePhase(.inactive)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)

        let calls = rig.screen.setCalls
        rig.coordinator.session?.tick()

        XCTAssertEqual(rig.screen.setCalls, calls, "the tick must not undo the restore")

        rig.coordinator.handleScenePhase(.active)

        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(0.5), accuracy: 1e-9)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testACallWithBirdiOpenKeepsTheScreenDim() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        rig.clock.now = rig.tuesday7.addingTimeInterval(-600)
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.coordinator.session?.tick()
        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(0.5), accuracy: 1e-9)

        // A minimized call: Birdi stays active, so no scene phase arrives.
        rig.calls.hasActiveCall = true
        rig.clock.now = rig.tuesday7.addingTimeInterval(-300)
        rig.coordinator.session?.tick()

        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(0.75), accuracy: 1e-9)
        XCTAssertFalse(rig.screen.setCalls.contains(0.6), "the old brightness is never written")
        rig.coordinator.exitBedside(.swipeUp)
    }

    // MARK: The alarm stops ringing (ACT-04, D-12)

    func testStoppingTheBedsideAlarmClosesBedsideModeAndGivesTheScreenBack() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        XCTAssertEqual(rig.coordinator.bedsideTargetID, entry.alarmKitID)
        XCTAssertEqual(rig.screen.brightness, 0)

        // The alarm starts ringing: Birdi notices, and Bedside Mode stays on.
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let began = await waitUntil { rig.coordinator.ringingAlarmID == entry.alarmKitID }
        XCTAssertTrue(began, "the ring was not noticed")
        XCTAssertNotNil(rig.coordinator.session)
        XCTAssertEqual(rig.coordinator.route?.id, "activeAlarm-\(entry.alarmKitID.uuidString)")

        // Someone stops it on AlarmKit's banner: the alarm leaves AlarmKit's live set.
        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let closed = await waitUntil { rig.coordinator.session == nil }
        XCTAssertTrue(closed, "Bedside Mode stayed on after the alarm stopped")

        XCTAssertNil(rig.coordinator.route)
        XCTAssertNil(rig.coordinator.ringingAlarmID)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertNil(rig.savedBrightness)
    }

    func testALabAlarmRingingNeverCountsAsARingOrEndsBedsideMode() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))

        // A lab alarm that also sits in the scheduler's store, so only the registry keeps it out of the targets.
        let labID = UUID()
        rig.engine.insertUntracked(id: labID, fireDate: rig.tuesday7)
        rig.services.labRegistry.add(LabEntry(id: labID, variant: "Crisp Chime", scheduledFor: rig.tuesday7))
        let store = ScheduledOccurrenceStore(defaults: rig.defaults)
        let labOccurrence = Occurrence(
            alarmID: UUID(), fireDate: rig.tuesday7, kind: .primary, originalFireDate: rig.tuesday7
        )
        store.save(store.load() + [ScheduledOccurrence(alarmKitID: labID, occurrence: labOccurrence)])

        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: labID)
        await rig.engine.emitLiveAlarms()
        // Give the stream consumer time to see it, then take the lab alarm away again.
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertNil(rig.coordinator.ringingAlarmID)
        await rig.engine.cancel(id: labID)
        await rig.engine.emitLiveAlarms()
        try await Task.sleep(for: .milliseconds(100))

        XCTAssertNil(rig.coordinator.ringingAlarmID)
        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertEqual(rig.coordinator.session?.isActive, true)
        // The clock is at the alarm time, so the sunrise holds full brightness (plan 02-07). The lab alarm did
        // not turn it off or end the session, which is what this test is about.
        XCTAssertEqual(rig.screen.brightness, 1)
    }

    func testAMissedAlertingUpdateStillEndsBedsideModeOnceTheFireTimeHasPassed() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))

        // The alarm rang and was stopped, and Birdi never saw it alerting: it is just gone after 07:00.
        rig.clock.now = rig.tuesday7.addingTimeInterval(30)
        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()

        let closed = await waitUntil { rig.coordinator.session == nil }
        XCTAssertTrue(closed, "Bedside Mode stayed on although the alarm was gone after its fire time")
        XCTAssertNil(rig.coordinator.route)
        XCTAssertNil(rig.coordinator.ringingAlarmID)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
    }

    func testTheBedsideAlarmDisappearingBeforeItsFireTimeDoesNotEndBedsideModeHere() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))

        // 06:00, an hour early: an I'm Up or an edit removed it. Plan 02-10 owns that exit.
        rig.clock.now = rig.tuesday7.addingTimeInterval(-3600)
        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        try await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertEqual(rig.coordinator.session?.isActive, true)
        XCTAssertEqual(rig.screen.brightness, 0)
    }

    // MARK: Active Alarm and Slide to Wake (ACT-04, BED-02, D-10, D-11)

    private func activeAlarmInfo(_ rig: Rig) -> ActiveAlarmInfo? {
        if case .activeAlarm(let info)? = rig.coordinator.route { return info }
        return nil
    }

    func testARingingBedsideAlarmOpensTheActiveAlarmAndSlideToWakeStopsItAndGivesTheScreenBack() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig, label: "Gym")
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        XCTAssertEqual(rig.coordinator.route, .bedside)

        // T0: the sunrise is at full, the alarm goes alerting, and the same cover switches to the Active Alarm.
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig) != nil }
        XCTAssertTrue(shown, "the Active Alarm did not open")

        let info = try XCTUnwrap(activeAlarmInfo(rig))
        XCTAssertEqual(info.alarmKitID, entry.alarmKitID)
        XCTAssertEqual(info.alarmID, entry.occurrence.alarmID)
        XCTAssertEqual(info.label, "Gym")
        XCTAssertEqual(info.fireDate, rig.tuesday7)
        XCTAssertEqual(info.kind, .primary)
        // The session keeps running underneath at full sunrise (D-10).
        XCTAssertEqual(rig.coordinator.session?.isActive, true)
        XCTAssertEqual(rig.screen.brightness, 1)
        XCTAssertTrue(rig.engine.stoppedIDs.isEmpty, "nothing stops the ring until Slide to Wake")

        await rig.coordinator.slideToWake()

        XCTAssertEqual(rig.engine.stoppedIDs, [entry.alarmKitID])
        XCTAssertNil(rig.coordinator.route)
        XCTAssertNil(rig.coordinator.session)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertNil(rig.savedBrightness)
    }

    func testAnEmptyLabelShowsAsAlarmOnTheActiveAlarm() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))

        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig) != nil }
        XCTAssertTrue(shown)

        XCTAssertEqual(activeAlarmInfo(rig)?.label, "Alarm")
    }

    func testSlideToWakeWithNoActiveAlarmStopsNothing() async {
        let rig = makeRig(brightness: 0.6)
        XCTAssertTrue(start(rig))

        await rig.coordinator.slideToWake()

        XCTAssertTrue(rig.engine.stoppedIDs.isEmpty)
        XCTAssertEqual(rig.coordinator.route, .bedside, "a stray call leaves Bedside Mode alone")
        XCTAssertEqual(rig.coordinator.session?.isActive, true)
    }

    // MARK: The ring ends, rings without Bedside Mode, and the prompt waits (D-10, D-12)

    func testAnActiveAlarmClosesAndBedsideModeEndsWhenAlarmKitStopsTheRing() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig) != nil }
        XCTAssertTrue(shown)

        // Stop on AlarmKit's banner: the alarm leaves the live set and Birdi's own stop is never called.
        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let closed = await waitUntil { rig.coordinator.route == nil }
        XCTAssertTrue(closed, "the Active Alarm stayed after the ring ended")

        XCTAssertNil(rig.coordinator.session)
        XCTAssertNil(rig.coordinator.ringingAlarmID)
        XCTAssertTrue(rig.engine.stoppedIDs.isEmpty)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertNil(rig.savedBrightness)
    }

    func testARingWithoutBedsideModeOpensTheActiveAlarmAndItsEndClosesIt() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig, label: "Gym")
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertNil(rig.coordinator.session)

        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig) != nil }
        XCTAssertTrue(shown, "a ring with Birdi open and no Bedside Mode did not open the Active Alarm")
        XCTAssertEqual(activeAlarmInfo(rig)?.label, "Gym")
        XCTAssertNil(rig.coordinator.session)
        XCTAssertTrue(rig.screen.setCalls.isEmpty, "no Bedside Mode, so the screen is left alone")

        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let closed = await waitUntil { rig.coordinator.route == nil }
        XCTAssertTrue(closed)
        XCTAssertTrue(rig.screen.setCalls.isEmpty)
    }

    func testSlideToWakeWithoutBedsideModeStopsTheRingAndClosesTheView() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig) != nil }
        XCTAssertTrue(shown)

        await rig.coordinator.slideToWake()

        XCTAssertEqual(rig.engine.stoppedIDs, [entry.alarmKitID])
        XCTAssertNil(rig.coordinator.route)
        XCTAssertTrue(rig.screen.setCalls.isEmpty)
    }

    func testAWakeUpCheckFollowUpRingingWhileBirdiIsOpenAlsoOpensTheActiveAlarm() async throws {
        // The check alarm is only scheduled when the notifier says notifications are allowed.
        let rig = makeRig(brightness: 0.6, notifier: FakeWakeUpCheckNotifier(authorization: .authorized))
        await rig.services.wakeUpChecks.refreshAuthorization()
        var draft = AlarmDraft.newAlarm()
        draft.wakeUpCheckEnabled = true
        draft.wakeUpCheckDelayMinutes = 5
        await rig.services.library.create(draft)
        await rig.services.scheduler.resyncAll(reason: .launch)
        rig.services.scheduler.liveAlarmDebounce = .seconds(60)
        rig.services.scheduler.startObserving()
        await Task.yield()
        defer { rig.services.scheduler.stopObserving() }
        let check = try XCTUnwrap(
            rig.services.scheduler.scheduledEntries().first {
                $0.occurrence.kind == .wakeUpCheck && $0.occurrence.originalFireDate == rig.tuesday7
            }
        )

        rig.clock.now = check.occurrence.fireDate
        rig.engine.setState(.alerting, for: check.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig) != nil }
        XCTAssertTrue(shown, "the follow-up alarm did not open the Active Alarm")

        let info = try XCTUnwrap(activeAlarmInfo(rig))
        XCTAssertEqual(info.kind, .wakeUpCheck)
        XCTAssertEqual(info.alarmKitID, check.alarmKitID)
        // The notification is due 5 minutes after the ring and the follow-up alarm rings a minute later.
        XCTAssertEqual(info.fireDate, rig.tuesday7.addingTimeInterval(6 * 60))
    }

    func testTheSystemTakingTheCoverDownEndsBedsideModeAndKeepsTheActiveAlarm() async throws {
        let rig = makeRig(brightness: 0.6)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig) != nil }
        XCTAssertTrue(shown)
        let ringing = rig.coordinator.route

        rig.coordinator.coverDismissed()

        XCTAssertNil(rig.coordinator.session)
        XCTAssertEqual(rig.screen.brightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.coordinator.route, ringing, "the Active Alarm is not in that cover")

        // SwiftUI can also call it once the session is already gone.
        rig.coordinator.coverDismissed()

        XCTAssertEqual(rig.coordinator.route, ringing)

        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let closed = await waitUntil { rig.coordinator.route == nil }
        XCTAssertTrue(closed, "the Active Alarm stayed after the ring ended")
    }

    func testTheAreYouUpPromptWaitsWhileAnyCoverIsShowing() async throws {
        let rig = makeRig(brightness: 0.6)
        let prompts = try XCTUnwrap(rig.services.wakeUpPrompts)
        XCTAssertFalse(prompts.coverBlocked)

        // Bedside Mode on, then off.
        XCTAssertTrue(start(rig))
        XCTAssertTrue(prompts.coverBlocked, "Bedside Mode is a cover")
        rig.coordinator.exitBedside(.swipeUp)
        XCTAssertFalse(prompts.coverBlocked)

        // An Active Alarm with no Bedside Mode, then its end.
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig) != nil }
        XCTAssertTrue(shown)
        XCTAssertTrue(prompts.coverBlocked, "the Active Alarm is a cover")

        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let closed = await waitUntil { rig.coordinator.route == nil }
        XCTAssertTrue(closed)
        XCTAssertFalse(prompts.coverBlocked, "the prompt may appear once the cover closes")
    }

    func testAnotherAlarmRingingDuringBedsideModeGivesTheBedsideScreenBackWhenItStops() async throws {
        let rig = makeRig(brightness: 0.6)
        var earlier = AlarmDraft.newAlarm()
        earlier.hour = 6
        earlier.minute = 0
        await rig.services.library.create(earlier)
        let entry = try await scheduleAndObserve(rig)
        defer { rig.services.scheduler.stopObserving() }
        let sixOClock = rig.tuesday7.addingTimeInterval(-3600)
        let other = try XCTUnwrap(
            rig.services.scheduler.scheduledEntries().first {
                $0.occurrence.kind == .primary && $0.occurrence.fireDate == sixOClock
            }
        )
        // Bedside Mode waits for 07:00, and the 06:00 alarm rings while it is running.
        XCTAssertTrue(rig.coordinator.start(alarmID: entry.occurrence.alarmID, fireDate: entry.occurrence.fireDate))
        rig.clock.now = sixOClock
        rig.engine.setState(.alerting, for: other.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let shown = await waitUntil { self.activeAlarmInfo(rig)?.alarmKitID == other.alarmKitID }
        XCTAssertTrue(shown)

        // Stopped on AlarmKit's banner: the session is still running, so its screen must come back. A dimmed
        // phone that cannot lock must never be left with no cover.
        await rig.engine.cancel(id: other.alarmKitID)
        await rig.engine.emitLiveAlarms()
        let back = await waitUntil { rig.coordinator.route == .bedside }
        XCTAssertTrue(back, "Bedside Mode was left running with no screen")

        XCTAssertEqual(rig.coordinator.session?.isActive, true)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.savedBrightness, 0.6)
        XCTAssertEqual(rig.services.wakeUpPrompts.coverBlocked, true)
    }
}

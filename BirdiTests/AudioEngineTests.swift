import BirdiCore
import BirdiShared
import Foundation
import SwiftData
import XCTest

@testable import Birdi

/// The pre-alarm sound: the controller on a fake player, and the Bedside session that owns it (AUD-01, D-13,
/// D-14, D-16). Time is whatever the test sets, so nothing waits and nothing plays.
@MainActor
final class AudioEngineTests: XCTestCase {
    /// An arbitrary fire time. The controller's window is 20 minutes long and ends here.
    private let fireDate = Date(timeIntervalSince1970: 1_800_000_000)
    private let fileURL = URL(fileURLWithPath: "/tmp/gentle_birds.m4a")

    private var window: WakeWindow {
        WakeWindow(start: fireDate.addingTimeInterval(-1200), fireDate: fireDate)
    }

    /// A moment `seconds` from the alarm: negative is before it.
    private func at(_ seconds: Double) -> Date {
        fireDate.addingTimeInterval(seconds)
    }

    private func makeController(_ player: FakeAudio, calls: FakeCalls = FakeCalls()) -> PreAlarmAudioController {
        PreAlarmAudioController(
            player: player, fileURL: fileURL, window: window, maxVolume: 0.4,
            isCallActive: { calls.hasActiveCall })
    }

    private func level(_ seconds: Double, started: Double) -> Float {
        AudioLevel.volume(at: at(seconds), window: window, maxVolume: 0.4, playbackStartedAt: at(started))
    }

    // MARK: The controller

    func testNothingIsPreparedBeforeTheWindow() {
        let player = FakeAudio()
        let controller = makeController(player)

        for seconds in [-3600.0, -1800, -1201] {
            controller.update(now: at(seconds))
        }

        XCTAssertTrue(player.calls.isEmpty)
    }

    func testTheFirstUpdateInsideTheWindowPreparesTheFileAndPlaysItSilently() {
        let player = FakeAudio()
        let controller = makeController(player)

        controller.update(now: at(-1200))

        XCTAssertEqual(player.calls, [.prepare(fileURL), .volume(0), .play])
        XCTAssertTrue(player.isPlaying)
    }

    func testTheVolumeFollowsTheCurveUpToTheAlarm() {
        let player = FakeAudio()
        let controller = makeController(player)
        controller.update(now: at(-1200))

        for seconds in [-600.0, -300, -1] {
            controller.update(now: at(seconds))
            XCTAssertEqual(player.volume, level(seconds, started: -1200), accuracy: 1e-6, "\(seconds)")
        }
        XCTAssertEqual(player.playCount, 1, "one start, then only the volume moves")
    }

    func testFromTheAlarmTimeThePlayerFadesOutAndThenStops() {
        let player = FakeAudio()
        let controller = makeController(player)
        controller.update(now: at(-1200))

        controller.update(now: at(0))

        XCTAssertEqual(player.volume, 0.4, accuracy: 1e-6)
        XCTAssertEqual(player.calls.last, .fadeOut(1))
        XCTAssertTrue(player.isPlaying, "still fading")

        controller.update(now: at(0.5))
        XCTAssertEqual(player.calls.last, .fadeOut(1), "the running fade is left alone")

        controller.update(now: at(1.01))
        XCTAssertEqual(player.calls.last, .stop)
        XCTAssertFalse(player.isPlaying)
    }

    func testAFirstTickLateInTheFadeSecondFadesOverWhatIsLeft() {
        let player = FakeAudio()
        let controller = makeController(player)
        controller.update(now: at(-1200))

        controller.update(now: at(0.75))

        XCTAssertEqual(player.volume, 0.1, accuracy: 1e-6)
        XCTAssertEqual(player.calls.last, .fadeOut(0.25))
    }

    func testPlaybackNeverStartsFromTheAlarmTimeOn() {
        let player = FakeAudio()
        let controller = makeController(player)

        controller.update(now: at(0))
        controller.update(now: at(30))

        XCTAssertEqual(player.playCount, 0)
        XCTAssertFalse(player.calls.contains(.prepare(fileURL)))
    }

    func testALateStartRisesOverThreeSeconds() {
        let player = FakeAudio()
        let controller = makeController(player)

        controller.update(now: at(-300))
        XCTAssertEqual(player.volume, 0)

        controller.update(now: at(-299))
        XCTAssertEqual(player.volume, level(-299, started: -300), accuracy: 1e-6)
        controller.update(now: at(-297))
        XCTAssertEqual(player.volume, level(-297, started: -300), accuracy: 1e-6)
    }

    func testAStoppedControllerNeverPlaysAgain() {
        let player = FakeAudio()
        let controller = makeController(player)
        controller.update(now: at(-600))

        controller.alarmBegan()
        controller.update(now: at(-500))

        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.playCount, 1)
    }

    // MARK: Calls and other interruptions (AUD-03, D-16)

    func testACallPausesTheSoundAndItResumesSoftlyWhenTheCallEndsBeforeTheAlarm() {
        let player = FakeAudio()
        let controller = makeController(player)
        controller.update(now: at(-600))

        controller.handle(.began, now: at(-500))
        controller.update(now: at(-499))

        XCTAssertTrue(controller.isInterrupted)
        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.calls.last, .pause)

        controller.handle(.ended, now: at(-300))

        XCTAssertFalse(controller.isInterrupted)
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.volume, 0, "a fresh soft start")
        controller.update(now: at(-299))
        XCTAssertEqual(player.volume, level(-299, started: -300), accuracy: 1e-6)
        XCTAssertEqual(player.playCount, 2)
    }

    func testACallThatEndsAfterTheAlarmStopsTheSoundForGood() {
        let player = FakeAudio()
        let controller = makeController(player)
        controller.update(now: at(-600))
        controller.handle(.began, now: at(-500))

        controller.handle(.ended, now: at(0))
        controller.update(now: at(-100))

        XCTAssertFalse(controller.isInterrupted)
        XCTAssertEqual(player.calls.last, .stop)
        XCTAssertEqual(player.playCount, 1)
    }

    func testACallStillOnAtTheAlarmTimeNeverPlaysAgain() {
        let player = FakeAudio()
        let controller = makeController(player)
        controller.update(now: at(-600))
        controller.handle(.began, now: at(-500))

        controller.update(now: at(0))
        controller.update(now: at(10))

        XCTAssertFalse(controller.isInterrupted)
        XCTAssertEqual(player.calls.last, .stop)
        XCTAssertEqual(player.playCount, 1)
    }

    func testWithNoEndNoticeThePlayerIsTriedAgainEveryFiveSeconds() {
        let player = FakeAudio()
        let controller = makeController(player)
        controller.update(now: at(-600))
        controller.handle(.began, now: at(-500))
        player.playResult = false

        controller.update(now: at(-496))
        XCTAssertEqual(player.playCount, 1, "not yet five seconds")
        controller.update(now: at(-495))
        XCTAssertEqual(player.playCount, 2)
        XCTAssertTrue(controller.isInterrupted, "refused, so it keeps waiting")
        controller.update(now: at(-491))
        XCTAssertEqual(player.playCount, 2)

        player.playResult = true
        controller.update(now: at(-490))

        XCTAssertEqual(player.playCount, 3)
        XCTAssertFalse(controller.isInterrupted)
        XCTAssertTrue(player.isPlaying)
    }

    func testAStartTheSystemRefusesIsTreatedLikeAnInterruption() {
        let player = FakeAudio()
        player.playResult = false
        let controller = makeController(player)

        controller.update(now: at(-1200))
        XCTAssertTrue(controller.isInterrupted)

        player.playResult = true
        controller.update(now: at(-1199))
        XCTAssertEqual(player.playCount, 1, "not every second")
        controller.update(now: at(-1195))

        XCTAssertFalse(controller.isInterrupted)
        XCTAssertTrue(player.isPlaying)
    }

    // MARK: Sound during a call (AUD-03, D-16)

    func testTheSoundComesBackDuringACall() {
        let player = FakeAudio()
        let calls = FakeCalls()
        let controller = makeController(player, calls: calls)
        controller.update(now: at(-600))

        calls.hasActiveCall = true
        controller.handle(.began, now: at(-500))
        XCTAssertFalse(player.isPlaying)
        controller.update(now: at(-495))

        XCTAssertEqual(player.sharesWithCallAtPlay, [false, true])
        XCTAssertFalse(controller.isInterrupted)
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.volume, 0, "a fresh soft start")
        controller.update(now: at(-494))
        XCTAssertEqual(player.volume, level(-494, started: -495), accuracy: 1e-6)
    }

    func testWhenTheCallEndsTheSoundLeavesTheSharedSession() {
        let player = FakeAudio()
        let calls = FakeCalls(hasActiveCall: true)
        let controller = makeController(player, calls: calls)
        controller.update(now: at(-600))

        calls.hasActiveCall = false
        controller.update(now: at(-500))

        XCTAssertEqual(player.sharesWithCallAtPlay, [true, false])
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.volume, 0, "a fresh soft start")
        controller.update(now: at(-499))
        XCTAssertEqual(player.playCount, 2, "one restart, not one a second")
    }

    func testASoundThatStartsDuringACallSharesFromTheStart() {
        let player = FakeAudio()
        let controller = makeController(player, calls: FakeCalls(hasActiveCall: true))

        controller.update(now: at(-1200))

        XCTAssertEqual(player.sharesWithCallAtPlay, [true])
        XCTAssertTrue(player.isPlaying)
    }

    func testACallTheSystemGivesNoRoomToStillPausesAndResumesTheSound() {
        let player = FakeAudio()
        let calls = FakeCalls()
        let controller = makeController(player, calls: calls)
        controller.update(now: at(-600))

        calls.hasActiveCall = true
        player.playResult = false
        controller.handle(.began, now: at(-500))
        controller.update(now: at(-495))
        XCTAssertTrue(controller.isInterrupted)
        controller.update(now: at(-491))
        XCTAssertEqual(player.playCount, 2, "not yet five seconds")
        controller.update(now: at(-490))
        XCTAssertEqual(player.playCount, 3)
        XCTAssertTrue(controller.isInterrupted)

        calls.hasActiveCall = false
        player.playResult = true
        controller.handle(.ended, now: at(-300))

        XCTAssertFalse(controller.isInterrupted)
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.sharesWithCallAtPlay, [false, true, true, false])
    }

    func testDuringACallTheSoundFadesAndStopsAtTheAlarmTime() {
        let player = FakeAudio()
        let calls = FakeCalls(hasActiveCall: true)
        let controller = makeController(player, calls: calls)
        controller.update(now: at(-600))

        controller.update(now: at(0))
        XCTAssertEqual(player.calls.last, .fadeOut(1))

        // A call that ends inside the fade starts nothing: the alarm time comes first.
        calls.hasActiveCall = false
        controller.update(now: at(0.5))
        XCTAssertEqual(player.calls.last, .fadeOut(1))

        controller.update(now: at(1.01))
        XCTAssertEqual(player.calls.last, .stop)
        controller.handle(.ended, now: at(2))
        controller.update(now: at(7))

        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.sharesWithCallAtPlay, [true])
    }

    func testAfterThreeInterruptionsInOneCallTheSoundWaitsForTheCallToEnd() {
        let player = FakeAudio()
        let calls = FakeCalls()
        let controller = makeController(player, calls: calls)
        controller.update(now: at(-600))
        calls.hasActiveCall = true

        for seconds in [-500.0, -490] {
            controller.handle(.began, now: at(seconds))
            controller.update(now: at(seconds + 5))
            XCTAssertTrue(player.isPlaying, "\(seconds)")
        }
        controller.handle(.began, now: at(-480))
        controller.update(now: at(-475))
        controller.update(now: at(-470))
        controller.handle(.ended, now: at(-465))

        XCTAssertEqual(player.playCount, 3, "no further try during this call")
        XCTAssertFalse(player.isPlaying)
        XCTAssertTrue(controller.isInterrupted)

        calls.hasActiveCall = false
        controller.update(now: at(-464))

        XCTAssertTrue(player.isPlaying)
        XCTAssertFalse(controller.isInterrupted)
        XCTAssertEqual(player.sharesWithCallAtPlay, [false, true, true, false])

        // The next call starts its own count.
        calls.hasActiveCall = true
        controller.update(now: at(-400))
        controller.handle(.began, now: at(-390))
        controller.update(now: at(-385))
        XCTAssertTrue(player.isPlaying)
    }

    // MARK: The Bedside session

    /// Every player the session asked for.
    @MainActor
    private final class Players {
        var all: [FakeAudio] = []
    }

    @MainActor
    private struct SessionRig {
        /// Held so the session's weak reference stays alive.
        let services: AppServices
        let players: Players
        let screen: FakeScreen
        let calls: FakeCalls
        let defaults: UserDefaults
        let clock: TestClock
        let fireDate: Date
        let session: BedsideSession

        var savedBrightness: Double? {
            defaults.object(forKey: BedsideSession.savedBrightnessKey) as? Double
        }
    }

    /// An in-memory session for the default 07:00 alarm, entered. The window is 06:40 to 07:00. The clock is
    /// Monday noon unless `secondsBefore` places it that long before the alarm before entering.
    private func makeSessionRig(
        sound: String? = "gentle_birds",
        secondsBefore: Double? = nil,
        tickSleep: @escaping WakeUpPromptCoordinator.Sleeper = BedsideEnvironment.hourSleep
    ) async -> SessionRig {
        let calendar = SchedulerHarness.newCalendar()
        let fireDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
        let clock = TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let players = Players()
        let screen = FakeScreen(brightness: 0.6)
        var environment = BedsideEnvironment(
            screen: screen, sleep: BedsideEnvironment.hourSleep, tickSleep: tickSleep)
        let calls = FakeCalls()
        environment.calls = calls
        environment.makeAudioPlayer = {
            let player = FakeAudio()
            players.all.append(player)
            return player
        }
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
        draft.audio.preAlarmSoundID = sound
        let alarm = await services.library.create(draft)
        if let secondsBefore {
            clock.now = fireDate.addingTimeInterval(-secondsBefore)
        }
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
            services: services, players: players, screen: screen, calls: calls, defaults: defaults,
            clock: clock, fireDate: fireDate, session: session)
    }

    private func tick(_ rig: SessionRig, secondsBefore: Double) {
        rig.clock.now = rig.fireDate.addingTimeInterval(-secondsBefore)
        rig.session.tick()
    }

    func testTheSessionPlaysTheAlarmsBundledLoopInsideTheWindow() async throws {
        let rig = await makeSessionRig()
        let player = try XCTUnwrap(rig.players.all.first)

        tick(rig, secondsBefore: 1800)
        XCTAssertEqual(player.playCount, 0, "nothing before the window")

        tick(rig, secondsBefore: 1200)
        tick(rig, secondsBefore: 600)

        let bundled = try XCTUnwrap(Bundle.main.url(forResource: "gentle_birds", withExtension: "m4a"))
        XCTAssertEqual(player.preparedURL?.path, bundled.path)
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(Double(player.volume), 0.4 * SunriseCurve.eased(0.5), accuracy: 1e-6)
        XCTAssertEqual(rig.players.all.count, 1)
    }

    func testAnAlarmWithNoPreAlarmSoundNeverCreatesAPlayer() async {
        let rig = await makeSessionRig(sound: nil)

        tick(rig, secondsBefore: 600)
        rig.session.exit(.swipeUp)

        XCTAssertTrue(rig.players.all.isEmpty)
    }

    func testExitingStopsThePlayingPlayer() async throws {
        let rig = await makeSessionRig()
        let player = try XCTUnwrap(rig.players.all.first)
        tick(rig, secondsBefore: 600)
        XCTAssertTrue(player.isPlaying)

        rig.session.exit(.swipeUp)

        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.calls.last, .stop)
    }

    func testStopAudioSilencesTheSessionWithoutEndingIt() async throws {
        let rig = await makeSessionRig()
        let player = try XCTUnwrap(rig.players.all.first)
        tick(rig, secondsBefore: 600)

        rig.session.stopAudio()
        tick(rig, secondsBefore: 500)

        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.playCount, 1)
        XCTAssertTrue(rig.session.isActive)
    }

    // MARK: Suspending for a call (AUD-03)

    func testSuspendingGivesTheScreenBackAndResumingTakesItAgain() async throws {
        let rig = await makeSessionRig()
        let player = try XCTUnwrap(rig.players.all.first)
        tick(rig, secondsBefore: 600)
        player.emit(.began)
        XCTAssertTrue(rig.session.isAudioInterrupted)

        rig.screen.isForeground = false
        rig.session.suspend()

        XCTAssertTrue(rig.session.isSuspended)
        XCTAssertTrue(rig.session.isActive)
        XCTAssertEqual(rig.screen.setCalls.last, 0.6, "the restore is still tried")
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)
        XCTAssertEqual(rig.savedBrightness, 0.6)
        let calls = rig.screen.setCalls
        tick(rig, secondsBefore: 500)
        rig.session.peek()
        XCTAssertEqual(rig.screen.setCalls, calls, "a suspended session leaves the screen alone")

        // A brightness chosen during the call does not replace the one from before Bedside Mode (D-23).
        rig.screen.deviceBrightness = 0.8
        rig.clock.now = rig.fireDate.addingTimeInterval(-400)
        rig.screen.isForeground = true
        rig.session.resume()

        XCTAssertFalse(rig.session.isSuspended)
        XCTAssertEqual(rig.savedBrightness, 0.6)
        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(2.0 / 3), accuracy: 1e-9)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        XCTAssertTrue(player.isPlaying, "the end notice never came, so the resumed tick tries again")

        rig.session.exit(.swipeUp)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testACallEndingWhileSuspendedDoesNotPlayUntilResumed() async throws {
        let rig = await makeSessionRig()
        let player = try XCTUnwrap(rig.players.all.first)
        tick(rig, secondsBefore: 600)
        player.emit(.began)
        rig.session.suspend()

        player.emit(.ended)

        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.playCount, 1)
        rig.session.exit(.background)
    }

    func testExitingASuspendedSessionLeavesTheScreenAsThePersonHasIt() async throws {
        let rig = await makeSessionRig()
        let player = try XCTUnwrap(rig.players.all.first)
        tick(rig, secondsBefore: 600)
        player.emit(.began)
        rig.screen.isForeground = false
        rig.session.suspend()
        rig.screen.deviceBrightness = 0.9

        rig.session.exit(.background)

        XCTAssertEqual(rig.screen.deviceBrightness, 0.9)
        XCTAssertEqual(rig.savedBrightness, 0.6, "kept for the next open")
        XCTAssertEqual(player.calls.last, .stop)
    }

    // MARK: The coordinator (D-14, D-16)

    @MainActor
    private struct CoordinatorRig {
        let services: AppServices
        let players: Players
        let screen: FakeScreen
        let calls: FakeCalls
        let defaults: UserDefaults
        let clock: TestClock
        let fireDate: Date
        /// The scheduled AlarmKit id of the 07:00 alarm Bedside Mode waits for.
        let targetID: UUID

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

    /// The default 07:00 alarm, scheduled, with Bedside Mode started for it ten minutes before it rings and the
    /// sound playing. The ring updates are handed to the coordinator directly.
    private func makeCoordinatorRig() async throws -> CoordinatorRig {
        let calendar = SchedulerHarness.newCalendar()
        let fireDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
        let clock = TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let screen = FakeScreen(brightness: 0.6)
        let players = Players()
        var environment = BedsideEnvironment.fake(screen: screen)
        let calls = FakeCalls()
        environment.calls = calls
        environment.makeAudioPlayer = {
            let player = FakeAudio()
            players.all.append(player)
            return player
        }
        let services = AppServices.make(
            engine: FakeAlarmEngine(),
            inMemory: true,
            defaults: defaults,
            isPad: false,
            bedsideEnvironment: environment,
            now: { clock.now },
            calendar: { calendar }
        )
        await services.library.create(AlarmDraft.newAlarm())
        await services.scheduler.resyncAll(reason: .launch)
        let entry = try XCTUnwrap(
            services.scheduler.scheduledEntries().first {
                $0.occurrence.kind == .primary && $0.occurrence.fireDate == fireDate
            })
        clock.now = fireDate.addingTimeInterval(-600)
        XCTAssertTrue(services.bedside.start(alarmID: entry.occurrence.alarmID, fireDate: fireDate))
        services.bedside.session?.tick()
        return CoordinatorRig(
            services: services, players: players, screen: screen, calls: calls, defaults: defaults,
            clock: clock, fireDate: fireDate, targetID: entry.alarmKitID)
    }

    /// Another scheduled alarm of Birdi's, so its ring counts and it is not the Bedside target.
    private func otherAlarmID(_ rig: CoordinatorRig) throws -> UUID {
        try XCTUnwrap(
            rig.services.scheduler.scheduledEntries().first {
                $0.alarmKitID != rig.targetID && $0.occurrence.kind == .primary
            }
        ).alarmKitID
    }

    private func ring(_ rig: CoordinatorRig, _ ids: UUID...) {
        rig.coordinator.handleLive(ids.map { LiveAlarm(id: $0, state: .alerting) })
    }

    func testAnyBirdiAlarmStartingToRingStopsTheSoundAtOnce() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)
        XCTAssertTrue(player.isPlaying)

        ring(rig, try otherAlarmID(rig))

        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.calls.last, .stop)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testTheSoundComesBackAfterAnotherAlarmsRingIsOver() async throws {
        let rig = try await makeCoordinatorRig()
        let other = try otherAlarmID(rig)
        ring(rig, other)
        rig.coordinator.session?.tick()
        XCTAssertEqual(rig.players.all.count, 1, "nothing new while it rings")

        ring(rig)
        rig.coordinator.session?.tick()

        XCTAssertEqual(rig.players.all.count, 2)
        XCTAssertTrue(rig.players.all[1].isPlaying)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testBedsideModeStartedDuringARingPlaysNothing() async throws {
        let rig = try await makeCoordinatorRig()
        let alarmID = try XCTUnwrap(rig.coordinator.session?.alarmID)
        rig.coordinator.exitBedside(.swipeUp)
        ring(rig, try otherAlarmID(rig))

        XCTAssertTrue(rig.coordinator.start(alarmID: alarmID, fireDate: rig.fireDate))
        rig.coordinator.session?.tick()

        XCTAssertEqual(rig.players.all.last?.playCount, 0)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testTheBackgroundDuringACallSuspendsAndReturningBeforeTheAlarmResumes() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)
        player.emit(.began)

        rig.leave()
        rig.coordinator.handleScenePhase(.background)

        XCTAssertEqual(rig.coordinator.route, .bedside)
        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertEqual(rig.screen.setCalls.last, 0.6)
        XCTAssertEqual(rig.savedBrightness, 0.6)
        XCTAssertFalse(rig.screen.isIdleTimerDisabled)

        rig.clock.now = rig.fireDate.addingTimeInterval(-300)
        rig.comeBack()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        XCTAssertEqual(rig.savedBrightness, 0.6)
        XCTAssertTrue(rig.screen.isIdleTimerDisabled)
        XCTAssertTrue(player.isPlaying)
        rig.coordinator.exitBedside(.swipeUp)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testACallThenSlideToWakeRestoresTheBrightnessFromBeforeBedsideMode() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)
        player.emit(.began)
        rig.leave()

        rig.clock.now = rig.fireDate.addingTimeInterval(-300)
        rig.comeBack()
        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        XCTAssertEqual(rig.screen.deviceBrightness, SunriseCurve.eased(0.75), accuracy: 1e-9)

        rig.clock.now = rig.fireDate
        ring(rig, rig.targetID)
        await rig.coordinator.slideToWake()

        XCTAssertNil(rig.coordinator.session)
        XCTAssertNil(rig.coordinator.route)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testReturningAtOrAfterTheAlarmTimeEndsBedsideMode() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)
        player.emit(.began)
        rig.leave()

        rig.clock.now = rig.fireDate
        rig.comeBack()

        XCTAssertNil(rig.coordinator.session)
        XCTAssertNil(rig.coordinator.route)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
        XCTAssertFalse(player.isPlaying)
    }

    func testLeavingBirdiDuringARingWithNoSessionKeepsTheActiveAlarm() async throws {
        let rig = try await makeCoordinatorRig()
        rig.coordinator.exitBedside(.swipeUp)
        ring(rig, rig.targetID)
        let route = try XCTUnwrap(rig.coordinator.route)
        XCTAssertNotEqual(route, .bedside)

        rig.leave()
        rig.comeBack()

        XCTAssertEqual(rig.coordinator.route, route)

        // It still closes when the ring stops.
        ring(rig)
        XCTAssertNil(rig.coordinator.route)
    }

    func testTheBackgroundWithNoCallHoldsTheSoundAndReturningResumesIt() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)

        rig.leave()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertEqual(player.calls.last, .hold)
        XCTAssertFalse(player.isPlaying)

        rig.comeBack()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, false)
        XCTAssertTrue(player.isPlaying)
        rig.coordinator.exitBedside(.swipeUp)
        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testAnAlarmStoppedDuringACallInTheBackgroundRestoresTheBrightnessAtTheNextOpen() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)
        player.emit(.began)
        rig.leave()
        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)

        // The alarm rings and is stopped while Birdi is still in the background.
        rig.clock.now = rig.fireDate
        ring(rig, rig.targetID)
        ring(rig)

        XCTAssertNil(rig.coordinator.session)
        XCTAssertNil(rig.coordinator.route)
        XCTAssertEqual(rig.savedBrightness, 0.6, "kept until a restore is confirmed")

        rig.comeBack()

        XCTAssertEqual(rig.screen.deviceBrightness, 0.6)
        XCTAssertNil(rig.savedBrightness)
    }

    func testACallWithBedsideModeOpenKeepsTheSoundPlaying() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)
        rig.calls.hasActiveCall = true
        player.emit(.began)
        XCTAssertFalse(player.isPlaying)

        rig.clock.now = rig.clock.now.addingTimeInterval(5)
        rig.coordinator.session?.tick()

        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.sharesWithCallAtPlay.last, true)
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testLeavingBirdiDuringACallHoldsTheSoundAndReturningStartsItAgain() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)
        rig.calls.hasActiveCall = true
        rig.coordinator.session?.tick()
        XCTAssertTrue(player.isPlaying)

        rig.leave()

        XCTAssertEqual(rig.coordinator.session?.isSuspended, true)
        XCTAssertEqual(player.calls.last, .hold)
        XCTAssertFalse(player.isPlaying)

        rig.comeBack()

        XCTAssertTrue(player.isPlaying, "at once, without waiting five seconds")
        XCTAssertEqual(player.sharesWithCallAtPlay, [false, true, true])
        rig.coordinator.exitBedside(.swipeUp)
    }

    func testAnAlarmRingingDuringACallStopsTheSoundAtOnce() async throws {
        let rig = try await makeCoordinatorRig()
        let player = try XCTUnwrap(rig.players.all.first)
        rig.calls.hasActiveCall = true
        rig.coordinator.session?.tick()
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.sharesWithCallAtPlay.last, true)
        let plays = player.playCount

        ring(rig, try otherAlarmID(rig))

        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.calls.last, .stop)
        rig.clock.now = rig.clock.now.addingTimeInterval(10)
        player.emit(.ended)
        rig.coordinator.session?.tick()
        XCTAssertEqual(player.playCount, plays)
        rig.coordinator.exitBedside(.swipeUp)
    }

    /// The seconds the tick loop asked to wait, one per pass.
    private actor SleepLog {
        var seconds: [TimeInterval] = []
        func add(_ value: TimeInterval) { seconds.append(value) }
    }

    /// The fade is one second long, so a tick has to land on the alarm time, not up to a second after it.
    func testTheTickLoopWakesAtTheAlarmTime() async {
        let log = SleepLog()
        let rig = await makeSessionRig(
            secondsBefore: 0.25,
            tickSleep: { seconds in
                await log.add(seconds)
                await BedsideEnvironment.hourSleep(seconds)
            })
        var waits: [TimeInterval] = []
        for _ in 0..<400 where waits.isEmpty {
            try? await Task.sleep(for: .milliseconds(5))
            waits = await log.seconds
        }

        XCTAssertEqual(waits.first ?? -1, 0.25, accuracy: 1e-6)
        rig.session.exit(.swipeUp)
    }
}

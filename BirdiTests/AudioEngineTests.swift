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

    private func makeController(_ player: FakeAudio) -> PreAlarmAudioController {
        PreAlarmAudioController(player: player, fileURL: fileURL, window: window, maxVolume: 0.4)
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

    // MARK: The Bedside session

    /// Every player the session asked for.
    @MainActor
    private final class Players {
        var all: [FakeAudio] = []
    }

    private struct SessionRig {
        /// Held so the session's weak reference stays alive.
        let services: AppServices
        let players: Players
        let clock: TestClock
        let fireDate: Date
        let session: BedsideSession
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
        var environment = BedsideEnvironment(
            screen: FakeScreen(brightness: 0.6), sleep: BedsideEnvironment.hourSleep, tickSleep: tickSleep)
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
        return SessionRig(services: services, players: players, clock: clock, fireDate: fireDate, session: session)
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

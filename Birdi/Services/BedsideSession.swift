import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData

/// Everything Bedside Mode reaches outside the app through. Tests build one from fakes, so a test run never
/// touches the real screen. Later plans add the light, audio and battery seams here as stored properties with
/// defaults, so existing call sites keep compiling.
struct BedsideEnvironment {
    var screen: any ScreenControlling
    /// How timers wait for a moment to arrive. Tests inject one they control.
    var sleep: WakeUpPromptCoordinator.Sleeper
    /// How the one second tick waits. The default and the fake wait an hour, so a unit test never sees a tick it
    /// did not ask for: tests call `tick()` themselves, and the peek tests' gated `sleep` never sees tick waits.
    var tickSleep: WakeUpPromptCoordinator.Sleeper = BedsideEnvironment.hourSleep
    /// Where the sunrise's light updates go. The no-op until Phase 5 adds HomeKit, so no HomeKit code is on the
    /// alarm path (SUN-03).
    var light: any LightControlService = NoOpLightControlService()
    /// Makes the player for one session's pre-alarm sound. The default is silent, so only the live app plays.
    var makeAudioPlayer: @MainActor () -> any AudioPlaying = { FakeAudio() }
    /// The battery Bedside Mode watches. The default tells nothing, so only the live app reads the device.
    var battery: any BatteryMonitoring = FakeBattery()
    /// The device volume, read before Bedside Mode starts. The default is full, so it warns about nothing.
    var readOutputVolume: @MainActor () -> Float = { 1 }
    /// Whether a call is active (D-24). The default has none, so only the live app asks the system.
    var calls: any CallObserving = FakeCalls()
    /// Whether a challenge on screen still needs auto-lock off. Auto-lock has this one owner when a session ends.
    var challengeNeedsScreen: @MainActor () -> Bool = { false }

    /// A wait that is cancelled with the tick loop, never reached in a test.
    nonisolated static let hourSleep: WakeUpPromptCoordinator.Sleeper = { _ in
        try? await Task.sleep(for: .seconds(3600))
    }

    @MainActor
    static func live() -> BedsideEnvironment {
        BedsideEnvironment(
            screen: UIKitScreen(),
            sleep: WakeUpPromptCoordinator.systemSleep,
            tickSleep: WakeUpPromptCoordinator.systemSleep,
            light: NoOpLightControlService(),
            makeAudioPlayer: { SystemAudioPlayer() },
            battery: UIDeviceBattery(),
            readOutputVolume: { SystemAudioPlayer.currentOutputVolume() },
            calls: SystemCallObserver()
        )
    }

    /// The fake screen, a sleeper that returns at once and a tick that never fires on its own.
    @MainActor
    static func fake(screen: FakeScreen) -> BedsideEnvironment {
        BedsideEnvironment(screen: screen, sleep: { _ in }, tickSleep: BedsideEnvironment.hourSleep)
    }
}

/// Why Bedside Mode ended. Every reason takes the same exit funnel, so every reason restores the screen.
enum BedsideExitReason: Equatable {
    case swipeUp
    case imUp
    case slideToWake
    case alarmStopped
    case lowBattery
    case alarmChanged
    case background
}

/// One run of Bedside Mode (BED-01, BED-02): dims the screen and keeps it on from `enter()` until `exit(_:)`.
///
/// `exit(_:)` is the one funnel that ends Bedside Mode, and it is idempotent, so any number of exit paths
/// (a swipe, the app going to the background, a low battery) can call it without undoing each other. The
/// brightness the user had is saved to `UserDefaults` at entry and removed only once a restore is confirmed,
/// that is, written while Birdi was in the foreground. An exit off the foreground, or Birdi being killed while
/// Bedside Mode is on, leaves it behind for `recoverSavedBrightness` to restore at the next open (D-08, D-23).
/// While Birdi is not active the saved brightness is lent back to the screen: `lendBrightness()` writes it and
/// `takeBrightnessBack()` dims again, and the session goes on in between (D-23).
///
/// It holds `services` weakly, like `WakeUpPromptCoordinator`, so later plans can read the alarm, the clock
/// and the library through it. Entering and exiting use only the screen and the defaults.
@MainActor
@Observable
final class BedsideSession {
    /// Where the brightness to give back is kept while Bedside Mode is on.
    static let savedBrightnessKey = "birdi.bedside.savedBrightness"

    /// The screen brightness while the clock is peeked (D-06).
    static let peekBrightness = 0.10
    /// How long a peek lasts before it is over: 0.3 s of fade in plus the 5 s hold (UI-SPEC motion summary).
    static let peekSeconds: TimeInterval = 5.3

    let alarmID: UUID
    let fireDate: Date
    /// True from a successful `enter()` until `exit(_:)`.
    private(set) var isActive = false
    /// True while Birdi is in the background: the screen is given back, the session and its sound, if it has
    /// one, stay (D-25, AUD-03).
    private(set) var isSuspended = false
    /// True while a tap has the clock brightened with the alarm time and the exit hint (D-06).
    private(set) var isPeeking = false
    /// True while the I'm Up button is shown. A tap inside the I'm Up window reveals it, and it hides again
    /// after the same wait as a peek (D-03). It is never shown outside the window.
    private(set) var isImUpRevealed = false
    /// True from the moment the person taps I'm Up until it is refused or the session ends, so a check that
    /// the alarm changed under Bedside Mode can tell the person's own I'm Up from someone else's change.
    @ObservationIgnored private(set) var isEndingByUser = false
    /// The sunrise wash for this moment, set by `tick()`. Nil while waiting for the window, and when the screen
    /// sunrise is off, so the screen stays black.
    private(set) var frame: SunriseFrame?
    /// How visible the dim clock is, 1 before the window and fading to 0 over the first 30 seconds of the screen
    /// sunrise (D-04). It stays 1 whenever there is no wash, so the clock never disappears into nothing.
    private(set) var clockOpacity = 1.0

    @ObservationIgnored private(set) weak var services: AppServices?
    @ObservationIgnored private let environment: BedsideEnvironment
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let onExit: (BedsideExitReason) -> Void
    /// The brightness to restore, kept in memory too so a cleared default cannot lose it.
    @ObservationIgnored private var savedBrightness: Double?
    /// True once a challenge is on screen over this session.
    @ObservationIgnored private var isUnderChallenge = false
    /// Bumped by every peek, so a wait that belongs to an older peek can tell it was replaced.
    @ObservationIgnored private var peekGeneration = 0
    /// The same for the I'm Up reveal.
    @ObservationIgnored private var revealGeneration = 0
    /// True from `lendBrightness()` until Birdi is active again, the session is suspended or it ends.
    @ObservationIgnored private var isBrightnessLent = false
    /// The ramp's brightness from the last tick, 0 until the window opens.
    @ObservationIgnored private var rampBrightness = 0.0
    @ObservationIgnored private var sunriseEngine: SunriseEngine?
    /// True once the scheduler has held this session's alarm, so only an alarm that was there can go missing.
    @ObservationIgnored private var wasScheduled = false
    /// The pre-alarm sound, nil when the alarm has none (D-16).
    @ObservationIgnored private var audio: PreAlarmAudioController?
    /// True once a ringing alarm stopped the sound.
    @ObservationIgnored private var isAudioSilenced = false
    /// The loop that calls `tick()` once a second. Cancelled by `exit(_:)`.
    @ObservationIgnored private var tickTask: Task<Void, Never>?

    init(
        alarmID: UUID,
        fireDate: Date,
        services: AppServices?,
        environment: BedsideEnvironment,
        defaults: UserDefaults,
        onExit: @escaping (BedsideExitReason) -> Void
    ) {
        self.alarmID = alarmID
        self.fireDate = fireDate
        self.services = services
        self.environment = environment
        self.defaults = defaults
        self.onExit = onExit
    }

    /// Saves the brightness, turns it to 0 and keeps the screen on. It refuses (and changes nothing) when there
    /// is no foreground screen to read, because a brightness that cannot be read cannot be given back.
    func enter() -> Bool {
        guard !isActive else { return true }
        guard takeScreen() else { return false }
        isActive = true
        environment.battery.start()
        wasScheduled = isScheduled
        startSunrise()
        return true
    }

    /// Saves the brightness to give back, dims to the target and keeps the screen on. A value already saved, in
    /// memory or in the defaults, has not been confirmed as restored, so it wins over the current reading, which
    /// may still be Bedside Mode's own dim one (D-23). False, changing nothing, when there is no foreground
    /// screen to read.
    private func takeScreen() -> Bool {
        let screen = environment.screen
        guard let current = screen.capture() else { return false }
        let original = savedBrightness ?? (defaults.object(forKey: Self.savedBrightnessKey) as? Double) ?? current
        savedBrightness = original
        defaults.set(original, forKey: Self.savedBrightnessKey)
        applyBrightness(targetBrightness)
        screen.isIdleTimerDisabled = true
        return true
    }

    /// Writes back the saved brightness exactly (no floor) and lets the screen lock again. The saved value is
    /// dropped only when the write was made in the foreground (D-23). Otherwise it is kept, and the next open
    /// applies it once more. Once dropped, a second call leaves the brightness alone.
    ///
    /// Accepted trade-off (D-23): Birdi cannot tell whether iOS took a write made off the foreground. If it did,
    /// the repeat at the next open can override a brightness the person chose in between.
    private func restoreScreen() {
        let screen = environment.screen
        var confirmed = true
        if let saved = savedBrightness ?? defaults.object(forKey: Self.savedBrightnessKey) as? Double {
            confirmed = screen.setBrightness(saved)
        }
        screen.isIdleTimerDisabled = environment.challengeNeedsScreen()
        if confirmed {
            savedBrightness = nil
            defaults.removeObject(forKey: Self.savedBrightnessKey)
        }
    }

    // MARK: Sunrise (SUN-01)

    /// Builds the wake window, the engine and the sound from the stored alarm and starts the one second loop. A
    /// session with no alarm behind it (no services, or the alarm is gone) has no sunrise and stays black.
    private func startSunrise() {
        guard let alarm = alarm() else { return }
        let window = WakeWindow(fireDate: fireDate, spec: alarm.spec)
        sunriseEngine = SunriseEngine(window: window, sunrise: alarm.sunrise)
        startAudio(alarm: alarm, window: window)
        startTickLoop()
    }

    private func startTickLoop() {
        let sleep = environment.tickSleep
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                // `self` is only held for the tick itself, not across the wait.
                guard let wait = self?.runLoopTick() else { return }
                await sleep(wait)
            }
        }
    }

    /// One pass of the loop. It returns how long to wait for the next one, or nil once the session is over,
    /// which ends the loop. The wait is one second, cut short so a tick lands on the alarm time: the sound's
    /// fade there is only one second long (D-14).
    private func runLoopTick() -> TimeInterval? {
        guard isActive else { return nil }
        tick()
        guard let services else { return 1 }
        let remaining = fireDate.timeIntervalSince(services.scheduler.now())
        return remaining > 0 ? min(1, max(remaining, 0.01)) : 1
    }

    // MARK: Pre-alarm sound (AUD-01)

    /// Sets up the alarm's chosen loop. No sound chosen, or one that is not bundled, means silence and no player.
    private func startAudio(alarm: WakeAlarm, window: WakeWindow) {
        guard let services, let url = Self.preAlarmSoundURL(for: alarm, catalog: services.catalog) else { return }
        let player = environment.makeAudioPlayer()
        player.onInterruption = { [weak self] interruption in self?.audioInterrupted(interruption) }
        let calls = environment.calls
        audio = PreAlarmAudioController(
            player: player, fileURL: url, window: window, maxVolume: alarm.audio.preAlarmMaxVolume,
            isCallActive: { calls.hasActiveCall })
    }

    /// The bundled file of the alarm's chosen loop, or nil when it has none or it is not in the app.
    static func preAlarmSoundURL(for alarm: WakeAlarm, catalog: SoundCatalog) -> URL? {
        guard let soundID = alarm.audio.preAlarmSoundID, let fileName = catalog.loopFileName(for: soundID) else {
            return nil
        }
        return Bundle.main.url(forResource: fileName, withExtension: nil)
    }

    /// True while a call (or another interruption) holds the sound back.
    var isAudioInterrupted: Bool { audio?.isInterrupted ?? false }

    /// A call that ends while Birdi is not on screen does not bring the sound back out there: the tick loop
    /// `resume()` restarts tries again.
    private func audioInterrupted(_ interruption: AudioInterruption) {
        guard let services, !(isSuspended && interruption == .ended) else { return }
        audio?.handle(interruption, now: services.scheduler.now())
    }

    /// An alarm is ringing: the sound stops at once, the session stays (D-14).
    func stopAudio() {
        isAudioSilenced = true
        audio?.alarmBegan()
    }

    /// The alarm that silenced the sound was not the one this session waits for, and it has stopped ringing: the
    /// sound can come back for this session's own window. Does nothing when nothing silenced it.
    func restartAudio() {
        guard isActive, isAudioSilenced, let alarm = alarm(), let window = sunriseEngine?.window else { return }
        isAudioSilenced = false
        startAudio(alarm: alarm, window: window)
    }

    // MARK: Background (D-25, AUD-03)

    /// Gives the screen back as an exit does, but keeps the session, and its sound if it has one, for
    /// `resume()`. The tick loop stops, so nothing ticks while suspended. The sound is held, because iOS silences
    /// an app in the background and the sound must start again on return.
    func suspend() {
        guard isActive, !isSuspended else { return }
        isSuspended = true
        isBrightnessLent = false
        tickTask?.cancel()
        tickTask = nil
        audio?.hold()
        isPeeking = false
        isImUpRevealed = false
        // A peek or reveal still waiting belongs to the screen that was just given back.
        peekGeneration += 1
        revealGeneration += 1
        restoreScreen()
    }

    /// Takes the screen again and restarts the tick loop. A brightness from before the suspend that was not
    /// confirmed as restored is still the one to give back; only after a confirmed restore is the current one
    /// saved.
    func resume() {
        guard isActive, isSuspended, takeScreen() else { return }
        isSuspended = false
        tick()
        // The tick can end the session, for a battery that ran low during the call.
        if isActive, sunriseEngine != nil {
            startTickLoop()
        }
    }

    /// First ends Bedside Mode when the battery is too low to keep the screen on (BED-03), or when the alarm it
    /// waits for was taken off the schedule. Otherwise recomputes the sunrise from the scheduler's clock and
    /// applies it. Nothing is accumulated between ticks, so a late or repeated tick lands on the right value.
    ///
    /// The brightness is set on every tick even when it did not change. iOS Auto-Brightness moves the hardware
    /// value on its own, and setting it again each second puts the ramp back within a second (SUN-02, D-09).
    func tick() {
        guard isActive, !isSuspended else { return }
        if BatteryGuard.isLow(environment.battery.read()) {
            exit(.lowBattery)
            return
        }
        guard let sunriseEngine, let services else { return }
        let now = services.scheduler.now()
        if wasAlarmRemoved(at: now) {
            exit(.alarmChanged)
            return
        }
        let output = sunriseEngine.update(now: now)
        if frame != output.frame { frame = output.frame }
        let clock = output.frame == nil ? 1 : sunriseEngine.window.clockOpacity(at: now)
        if clockOpacity != clock { clockOpacity = clock }
        rampBrightness = output.screenBrightness ?? 0
        applyBrightness(targetBrightness)
        if let command = output.light { send(command) }
        audio?.update(now: now)
    }

    /// True when the scheduler holds this session's occurrence. It is matched by alarm and fire date, not by
    /// AlarmKit id, because a resync can create the same alarm again under a new id.
    private var isScheduled: Bool {
        guard let services else { return false }
        return services.scheduler.scheduledEntries().contains {
            $0.occurrence.kind == .primary && $0.occurrence.alarmID == alarmID && $0.occurrence.fireDate == fireDate
        }
    }

    /// True when the alarm this session waits for was deleted, switched off or moved before it could ring, so
    /// there is nothing left to wake up to. Never for the person's own I'm Up, and never from the alarm time on,
    /// where the ring handling owns the session. While a resync is running the stored entries can be half
    /// written, and while the saved alarms are unavailable the schedule cannot be trusted, so neither counts.
    private func wasAlarmRemoved(at now: Date) -> Bool {
        guard let services, !isEndingByUser, now < fireDate,
            !services.scheduler.isResyncing, services.scheduler.pause != .storageUnavailable
        else { return false }
        guard isScheduled else { return wasScheduled }
        wasScheduled = true
        return false
    }

    /// Hands one light update to the light service without waiting for it. Errors are ignored on purpose: lights
    /// must never delay the screen or the alarm, so a slow or failing light backend can only miss a step (T-02-18).
    private func send(_ command: LightCommand) {
        Task { [weak self] in
            _ = try? await self?.environment.light.apply(
                brightness: command.brightness, kelvin: command.kelvin, accessoryIDs: command.accessoryIDs)
        }
    }

    // MARK: Leaving the active state (D-23)

    /// Writes the saved brightness back while Birdi is still on screen but not active, because a write at the
    /// background can be too late. Only the brightness changes: the session keeps running, auto-lock stays off
    /// and the saved value is kept, since nothing here confirms that iOS took the write.
    func lendBrightness() {
        guard isActive, !isSuspended, let savedBrightness else { return }
        isBrightnessLent = true
        environment.screen.setBrightness(savedBrightness)
    }

    /// Dims again after `lendBrightness()`, at once. Does nothing when nothing is lent. If the screen cannot be
    /// read yet, the next tick writes the value.
    func takeBrightnessBack() {
        guard isBrightnessLent else { return }
        isBrightnessLent = false
        applyBrightness(targetBrightness)
    }

    // MARK: Brightness

    /// The brightness the screen should be at: the ramp's value (0 while waiting for the sunrise). A peek lifts
    /// it to at least 0.10, and when the ramp is already brighter the ramp wins.
    private var targetBrightness: Double {
        if isUnderChallenge { return 1 }
        return isPeeking ? max(rampBrightness, Self.peekBrightness) : rampBrightness
    }

    /// The one place Bedside Mode sets its own brightness while it runs, so the sunrise ramp is added here and
    /// nowhere else. Giving the user's own brightness back stays in `restoreScreen()` and `lendBrightness()`. It
    /// writes only in the foreground and never while the brightness is lent: otherwise the one second tick would
    /// undo the brightness that was just given back. The lent check does not depend on iOS having changed the
    /// scene state by the time SwiftUI reports the phase.
    private func applyBrightness(_ value: Double) {
        guard !isBrightnessLent, environment.screen.brightness != nil else { return }
        environment.screen.setBrightness(value)
    }

    /// A challenge is read and worked on at full brightness, whatever the sunrise is at.
    func holdFullBrightness() {
        guard isActive else { return }
        isUnderChallenge = true
        applyBrightness(targetBrightness)
    }

    // MARK: Peek (D-06)

    /// Brightens the clock to 0.10 for about 5 seconds so the person can read the time and the alarm. A tap
    /// while peeking starts the wait again. Does nothing outside a running session.
    ///
    /// Each peek bumps a generation. A wait that finds a newer generation, or a session that has exited, ends
    /// without touching the screen, so a late end never raises brightness over a newer peek or over the
    /// brightness `exit(_:)` gave back (T-02-11).
    func peek() {
        guard isActive, !isSuspended else { return }
        peekGeneration += 1
        let generation = peekGeneration
        isPeeking = true
        applyBrightness(targetBrightness)
        let sleep = environment.sleep
        Task { [weak self] in
            await sleep(Self.peekSeconds)
            guard let self, self.isActive, self.peekGeneration == generation else { return }
            self.isPeeking = false
            self.applyBrightness(self.targetBrightness)
        }
    }

    // MARK: I'm Up (D-03)

    /// The alarm this session was started for, read from the saved alarms. Nil when there is no services
    /// object or the alarm no longer exists.
    func alarm() -> WakeAlarm? {
        guard let services else { return nil }
        return Self.alarm(id: alarmID, in: services.container.mainContext)
    }

    /// The saved alarm with this id, or nil.
    static func alarm(id: UUID, in context: ModelContext) -> WakeAlarm? {
        var descriptor = FetchDescriptor<WakeAlarm>(predicate: #Predicate<WakeAlarm> { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    /// True while the Phase 1 I'm Up window is open for this session's alarm: from the window start until the
    /// alarm rings. False when the alarm or the services are gone. It reads the scheduler's clock each time.
    var isImUpAvailable: Bool {
        guard let services, let alarm = alarm() else { return false }
        return BirdiCore.isImUpAvailable(now: services.scheduler.now(), fireDate: fireDate, spec: alarm.spec)
    }

    /// How strongly the I'm Up label shows: 0.40 at the start of the window rising to 0.90 at the alarm (UI-SPEC),
    /// so a dim room is never glared at. 0.40 whenever there is no wash (D-03).
    var controlOpacity: Double { frame?.controlOpacity ?? 0.40 }

    /// Shows the I'm Up button for about 5 seconds, the first of two steps (a second tap on the labeled button
    /// acts), so a half-asleep tap cannot turn the alarm off (T-02-10). Does nothing outside the window.
    func revealImUp() {
        guard isActive, !isSuspended, isImUpAvailable else { return }
        revealGeneration += 1
        let generation = revealGeneration
        isImUpRevealed = true
        let sleep = environment.sleep
        Task { [weak self] in
            await sleep(Self.peekSeconds)
            guard let self, self.isActive, self.revealGeneration == generation else { return }
            self.isImUpRevealed = false
        }
    }

    /// Runs Phase 1 "I'm Up" for this alarm (cancels this ring) and, when it worked, ends Bedside Mode. When the
    /// window is closed the library refuses and nothing changes, so the session stays on.
    func imUp() async {
        guard isActive, !isEndingByUser, let services, let alarm = alarm() else { return }
        isEndingByUser = true
        let worked = await services.library.imUp(alarm, occurrence: fireDate)
        if worked {
            exit(.imUp)
        } else {
            isEndingByUser = false
        }
    }

    /// The single funnel every exit path goes through. It restores the saved brightness exactly (no floor),
    /// lets the screen lock again, then tells the owner. The saved value is removed only when that restore is
    /// confirmed (see `restoreScreen()`). A second call does nothing.
    func exit(_ reason: BedsideExitReason) {
        guard isActive else { return }
        isActive = false
        isBrightnessLent = false
        tickTask?.cancel()
        tickTask = nil
        audio?.stop()
        audio = nil
        environment.battery.stop()
        isPeeking = false
        isImUpRevealed = false
        // A session suspended in the foreground has nothing saved any more, so this leaves the brightness alone.
        // One suspended off the foreground still holds the value, so this tries the restore again.
        restoreScreen()
        onExit(reason)
    }

    /// Finishes a restore that was never confirmed: Bedside Mode ended off the foreground, or Birdi was killed
    /// while it was on (D-08, D-23). It does nothing when no value was saved. With Birdi not yet in the
    /// foreground it keeps the value, so the next call (the scene becoming active) can still restore it.
    static func recoverSavedBrightness(screen: any ScreenControlling, defaults: UserDefaults) {
        guard let saved = defaults.object(forKey: savedBrightnessKey) as? Double else { return }
        guard screen.setBrightness(saved) else { return }
        defaults.removeObject(forKey: savedBrightnessKey)
    }
}

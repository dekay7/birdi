import Foundation
import Observation

/// Everything Bedside Mode reaches outside the app through. Tests build one from fakes, so a test run never
/// touches the real screen. Later plans add the light, audio and battery seams here as stored properties with
/// defaults, so existing call sites keep compiling.
struct BedsideEnvironment {
    var screen: any ScreenControlling
    /// How timers wait for a moment to arrive. Tests inject one they control.
    var sleep: WakeUpPromptCoordinator.Sleeper

    @MainActor
    static func live() -> BedsideEnvironment {
        BedsideEnvironment(screen: UIKitScreen(), sleep: WakeUpPromptCoordinator.systemSleep)
    }

    /// The fake screen and a sleeper that returns at once.
    @MainActor
    static func fake(screen: FakeScreen) -> BedsideEnvironment {
        BedsideEnvironment(screen: screen, sleep: { _ in })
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
/// `exit(_:)` is the only place that gives the screen back, and it is idempotent, so any number of exit paths
/// (a swipe, the app going to the background, a low battery) can call it without undoing each other. The
/// brightness the user had is saved to `UserDefaults` at entry and removed at exit, so Birdi being killed
/// while Bedside Mode is on leaves it behind for `recoverSavedBrightness` to restore on the next launch (D-08).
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
    /// True while a tap has the clock brightened with the alarm time and the exit hint (D-06).
    private(set) var isPeeking = false

    @ObservationIgnored private(set) weak var services: AppServices?
    @ObservationIgnored private let environment: BedsideEnvironment
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let onExit: (BedsideExitReason) -> Void
    /// The brightness to restore, kept in memory too so a cleared default cannot lose it.
    @ObservationIgnored private var savedBrightness: Double?
    /// Bumped by every peek, so a wait that belongs to an older peek can tell it was replaced.
    @ObservationIgnored private var peekGeneration = 0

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
        let screen = environment.screen
        guard let current = screen.brightness else { return false }
        savedBrightness = current
        defaults.set(current, forKey: Self.savedBrightnessKey)
        applyBrightness(targetBrightness)
        screen.isIdleTimerDisabled = true
        isActive = true
        return true
    }

    // MARK: Brightness

    /// The brightness the screen returns to when a peek ends: 0 while waiting for the sunrise. A later plan
    /// replaces this with the ramp value, so the peek ending needs no other change.
    private var targetBrightness: Double { 0 }

    /// The one place Bedside Mode sets the brightness while it runs, so the sunrise ramp is added here and
    /// nowhere else. Giving the user's own brightness back stays in `exit(_:)`.
    private func applyBrightness(_ value: Double) {
        environment.screen.setBrightness(value)
    }

    // MARK: Peek (D-06)

    /// Brightens the clock to 0.10 for about 5 seconds so the person can read the time and the alarm. A tap
    /// while peeking starts the wait again. Does nothing outside a running session.
    ///
    /// Each peek bumps a generation. A wait that finds a newer generation, or a session that has exited, ends
    /// without touching the screen, so a late end never raises brightness over a newer peek or over the
    /// brightness `exit(_:)` gave back (T-02-11).
    func peek() {
        guard isActive else { return }
        peekGeneration += 1
        let generation = peekGeneration
        isPeeking = true
        applyBrightness(Self.peekBrightness)
        let sleep = environment.sleep
        Task { [weak self] in
            await sleep(Self.peekSeconds)
            guard let self, self.isActive, self.peekGeneration == generation else { return }
            self.isPeeking = false
            self.applyBrightness(self.targetBrightness)
        }
    }

    /// The single funnel every exit path goes through. It restores the saved brightness exactly (no floor),
    /// lets the screen lock again, removes the saved value, then tells the owner. A second call does nothing.
    func exit(_ reason: BedsideExitReason) {
        guard isActive else { return }
        isActive = false
        isPeeking = false
        let screen = environment.screen
        if let saved = savedBrightness ?? defaults.object(forKey: Self.savedBrightnessKey) as? Double {
            screen.setBrightness(saved)
        }
        screen.isIdleTimerDisabled = false
        savedBrightness = nil
        defaults.removeObject(forKey: Self.savedBrightnessKey)
        onExit(reason)
    }

    /// Gives back the brightness a Bedside Mode that never exited left behind (Birdi was killed, D-08). It does
    /// nothing when no value was saved. With no foreground screen yet it keeps the value, so the next call (the
    /// scene becoming active) can still restore it.
    static func recoverSavedBrightness(screen: any ScreenControlling, defaults: UserDefaults) {
        guard let saved = defaults.object(forKey: savedBrightnessKey) as? Double else { return }
        guard screen.brightness != nil else { return }
        screen.setBrightness(saved)
        defaults.removeObject(forKey: savedBrightnessKey)
    }
}

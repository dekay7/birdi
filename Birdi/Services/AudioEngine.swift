import AVFoundation
import BirdiCore
import Foundation

// The pre-alarm sound of Bedside Mode (AUD-01, AUD-02, AUD-03). This is the only file in the app that plays
// audio. The audio session is configured here and, while a Mantra challenge listens, in
// Challenges/MantraListener.swift. Everything above talks to `AudioPlaying`, so the whole behavior runs
// in CI against `FakeAudio` without playing anything. During a phone call the sound uses a second session setup
// that mixes with the call; iOS may still refuse it, and then the sound stays paused (D-16).

/// What the system says about Birdi's audio being interrupted, by a phone call for example.
enum AudioInterruption: Equatable {
    case began
    case ended
}

/// One looping sound.
@MainActor
protocol AudioPlaying: AnyObject {
    /// Gets the looping sound ready. Throws when the audio session or the file will not open.
    func prepare(fileURL: URL) throws
    /// Starts or continues playback. False when the system refused.
    func play() -> Bool
    func pause()
    /// Whether the next `prepare` or `play` shares the audio session with a call that is going on (D-16).
    var sharesWithCall: Bool { get set }
    /// Pauses and gives the audio session back, keeping the sound ready. `play()` takes the session again.
    func hold()
    /// Ends playback and gives the audio session back.
    func stop()
    /// Ramps the volume down to silence over `seconds`. Setting `volume` afterwards cancels the ramp.
    func fadeOut(over seconds: TimeInterval)
    /// The player's own volume, 0...1. The device volume scales it; Birdi never changes that one (D-15).
    var volume: Float { get set }
    var isPlaying: Bool { get }
    /// The device volume, 0...1. Read only.
    func outputVolume() -> Float
    var onInterruption: ((AudioInterruption) -> Void)? { get set }
}

/// The real player.
///
/// Outside a call the session is `.playAndRecord` with `.defaultToSpeaker` and no other option (user decision
/// 2026-12-20, replacing `.playback`): `.playback` follows an idle Bluetooth route, so the sound could vanish
/// into earbuds in their case, while this pair keeps the speaker. On top of that the output is forced to the
/// speaker unless wired headphones are connected, again after every route change (AUD-02).
///
/// During a call (`sharesWithCall`) the session is `.playback` with `.mixWithOthers` and the output is left alone
/// (user decision 2026-12-24). iOS does not let an app activate `.playAndRecord` while another app hosts a call,
/// and a session that does not mix cannot be activated over it either. The call keeps its audio and its output:
/// one held at the ear must not jump to the speaker (D-16).
///
/// This player never records and never touches the audio input, and Birdi never sets the system volume.
@MainActor
final class SystemAudioPlayer: AudioPlaying {
    private var player: AVAudioPlayer?
    private var observers: [any NSObjectProtocol] = []
    /// True while the loop should be sounding, so a route change that paused it starts it again.
    private var wantsPlayback = false
    var onInterruption: ((AudioInterruption) -> Void)?

    var volume: Float = 0 {
        didSet { player?.volume = volume }
    }

    var isPlaying: Bool { player?.isPlaying ?? false }

    var sharesWithCall = false

    func hold() {
        guard player != nil else { return }
        pause()
        // Birdi has no audio background mode, so iOS would silence it anyway. Apple advises giving the session
        // back before that.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func prepare(fileURL: URL) throws {
        let next = try AVAudioPlayer(contentsOf: fileURL)
        try activateSession()
        next.numberOfLoops = -1
        next.volume = volume
        next.prepareToPlay()
        player = next
        applyRoute()
        observeSession()
    }

    func play() -> Bool {
        // A failed activation is how iOS refuses: the sound stays paused and is tried again, during a call that
        // gives no room for it as well as after a resume that came too early.
        guard let player, (try? activateSession()) != nil else { return false }
        applyRoute()
        wantsPlayback = player.play()
        return wantsPlayback
    }

    func pause() {
        wantsPlayback = false
        player?.pause()
    }

    func stop() {
        wantsPlayback = false
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
        guard player != nil else { return }
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func fadeOut(over seconds: TimeInterval) {
        player?.setVolume(0, fadeDuration: seconds)
    }

    func outputVolume() -> Float {
        Self.currentOutputVolume()
    }

    /// The device volume now, for the warning before Bedside Mode starts. It only reads: it neither configures
    /// nor activates the session, so nothing that is playing is touched.
    static func currentOutputVolume() -> Float {
        AVAudioSession.sharedInstance().outputVolume
    }

    /// Sets the category for the moment and activates it. Each `setCategory` call stays on one line, which
    /// `scripts/check_guards.sh` relies on to allow mixing with `.playback` only.
    private func activateSession() throws {
        let session = AVAudioSession.sharedInstance()
        if sharesWithCall {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        } else {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        }
        try session.setActive(true)
    }

    private func observeSession() {
        guard observers.isEmpty else { return }
        let session = AVAudioSession.sharedInstance()
        let center = NotificationCenter.default
        // The legacy interruption notification: its iOS 27 replacement does not compile with Xcode 26.
        let interruptions = center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: session, queue: .main
        ) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated { self?.interrupted(type: type) }
        }
        let routeChanges = center.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: session, queue: .main
        ) { [weak self] note in
            let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            MainActor.assumeIsolated { self?.routeChanged(reason: reason) }
        }
        observers = [interruptions, routeChanges]
    }

    private func interrupted(type: UInt?) {
        switch type.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) {
        case .began?:
            wantsPlayback = false
            onInterruption?(.began)
        case .ended?:
            onInterruption?(.ended)
        default:
            break
        }
    }

    private func routeChanged(reason: UInt?) {
        // Birdi's own override is reported as a route change too; answering it would never end.
        guard wantsPlayback, reason != AVAudioSession.RouteChangeReason.override.rawValue else { return }
        applyRoute()
        if player?.isPlaying == false {
            player?.play()
        }
    }

    private func applyRoute() {
        // While the sound shares with a call, the call owns the output, also across a route change.
        guard !sharesWithCall else { return }
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs.map { AudioPortKind($0.portType) }
        let toSpeaker = AudioRoutePolicy.shouldOverrideToSpeaker(outputs: outputs)
        try? session.overrideOutputAudioPort(toSpeaker ? .speaker : .none)
    }
}

extension AudioPortKind {
    fileprivate init(_ port: AVAudioSession.Port) {
        switch port {
        case .builtInSpeaker: self = .builtInSpeaker
        case .builtInReceiver: self = .builtInReceiver
        // USB-C earphones report as USB audio, and they are wired headphones.
        case .headphones, .usbAudio: self = .wiredHeadphones
        case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE: self = .bluetooth
        case .airPlay: self = .airPlay
        case .carAudio: self = .carAudio
        default: self = .other
        }
    }
}

/// In-memory player used by tests and previews. It records what it was asked to do and plays nothing.
@MainActor
final class FakeAudio: AudioPlaying {
    enum Call: Equatable {
        case prepare(URL)
        case play
        case pause
        case hold
        case stop
        case volume(Float)
        case fadeOut(TimeInterval)
    }

    private(set) var calls: [Call] = []
    private(set) var isPlaying = false
    var onInterruption: ((AudioInterruption) -> Void)?

    var volume: Float = 1 {
        didSet { calls.append(.volume(volume)) }
    }

    func prepare(fileURL: URL) throws {
        calls.append(.prepare(fileURL))
    }

    var sharesWithCall = false
    /// What `sharesWithCall` was at each `play()`.
    private(set) var sharesWithCallAtPlay: [Bool] = []

    func play() -> Bool {
        calls.append(.play)
        sharesWithCallAtPlay.append(sharesWithCall)
        isPlaying = playResult
        return playResult
    }

    func pause() {
        calls.append(.pause)
        isPlaying = false
    }

    func hold() {
        calls.append(.hold)
        isPlaying = false
    }

    func stop() {
        calls.append(.stop)
        isPlaying = false
    }

    func fadeOut(over seconds: TimeInterval) {
        calls.append(.fadeOut(seconds))
    }

    func outputVolume() -> Float {
        outputVolumeValue
    }

    // MARK: Test controls

    /// What `outputVolume()` reports.
    var outputVolumeValue: Float = 0.5
    /// False plays a system that refuses to start, as during a phone call.
    var playResult = true

    /// Plays the system reporting an interruption.
    func emit(_ interruption: AudioInterruption) {
        onInterruption?(interruption)
    }

    var playCount: Int { calls.filter { $0 == .play }.count }

    var preparedURL: URL? {
        calls.compactMap { call in
            if case .prepare(let url) = call { return url }
            return nil
        }.last
    }
}

/// Drives one player through one wake window: silent start at the window start, up the sunrise's curve, a short
/// fade at the alarm time (D-13, D-14). An interruption, such as a phone call coming in, pauses the sound, and it
/// is tried again only before the alarm time: during the call in a session that shares with it, and if iOS refuses
/// that, after the call (AUD-03, D-16). It reads no clock; every call is told what time it is.
@MainActor
final class PreAlarmAudioController {
    /// How often a paused sound is tried again when the system never says the interruption ended.
    static let retrySeconds: TimeInterval = 5
    /// How many interruptions in one call it takes before the sound waits for the call to end.
    static let maxCallInterruptions = 3

    /// True while the sound should be playing and the system will not let it.
    private(set) var isInterrupted = false

    private let player: any AudioPlaying
    private let fileURL: URL
    private let window: WakeWindow
    private let maxVolume: Float
    private let isCallActive: @MainActor () -> Bool
    private var isPrepared = false
    /// When playback started, for the soft start. Nil until it has.
    private var playbackStartedAt: Date?
    /// When playback was last tried or interrupted, for the retry.
    private var lastAttemptAt: Date?
    /// Whether a call was active when playback was last tried, so the session in use is that of a shared sound.
    private var sharesWithCall = false
    /// How often the sound was interrupted while playing during the call that is going on.
    private var callInterruptions = 0
    private var isFadingOut = false
    /// True once it is over for good.
    private var isStopped = false

    init(
        player: any AudioPlaying,
        fileURL: URL,
        window: WakeWindow,
        maxVolume: Float,
        isCallActive: @escaping @MainActor () -> Bool = { false }
    ) {
        self.player = player
        self.fileURL = fileURL
        self.window = window
        self.maxVolume = maxVolume
        self.isCallActive = isCallActive
    }

    /// Brings the player to where it should be at `now`. Call it once a second and once at the alarm time.
    func update(now: Date) {
        guard !isStopped else { return }
        if now >= window.fireDate {
            fadeOut(now: now)
        } else if isInterrupted {
            retry(now: now)
        } else if playbackStartedAt != nil {
            if isCallActive() == sharesWithCall {
                setVolume(at: now)
            } else {
                // A call began or ended with the sound playing: start it again in the session for that.
                start(now: now)
            }
        } else if now >= window.start {
            start(now: now)
        }
    }

    /// Follows the system's interruption notices. From the alarm time there is nothing left to pause or resume,
    /// so either notice ends playback for good.
    func handle(_ interruption: AudioInterruption, now: Date) {
        guard !isStopped, isPrepared else { return }
        guard AudioResumePolicy.shouldResume(now: now, fireDate: window.fireDate) else {
            stop()
            return
        }
        switch interruption {
        case .began:
            if !isInterrupted, playbackStartedAt != nil, isCallActive() {
                callInterruptions += 1
            }
            isInterrupted = true
            lastAttemptAt = now
            player.pause()
        case .ended:
            if isInterrupted || !player.isPlaying {
                start(now: now)
            }
        }
    }

    /// An alarm is ringing: silence at once, so the sound never covers AlarmKit's tone (D-14).
    func alarmBegan() {
        stop()
    }

    /// Birdi is leaving the screen, where iOS silences the sound without always saying so (D-24). A playing sound
    /// goes quiet, gives the audio session back and counts as interrupted, so the next update starts it at once. A
    /// sound already interrupted stays as it is.
    func hold() {
        guard !isStopped, !isInterrupted, playbackStartedAt != nil else { return }
        isInterrupted = true
        lastAttemptAt = nil
        player.hold()
    }

    /// Ends playback for good.
    func stop() {
        guard !isStopped else { return }
        isStopped = true
        isInterrupted = false
        player.onInterruption = nil
        player.stop()
    }

    /// Starts or restarts playback, with a fresh soft start, sharing the session when a call is active. A refusal
    /// (iOS giving the sound no room during a call) counts as an interruption, so it is tried again and Bedside
    /// Mode survives the call going to the background.
    ///
    /// A call that interrupted the sound `maxCallInterruptions` times gets no further try, so the sound does not
    /// start and stop all through it. The count goes back to 0 once no call is active.
    private func start(now: Date) {
        let isInCall = isCallActive()
        if !isInCall {
            callInterruptions = 0
        }
        guard callInterruptions < Self.maxCallInterruptions else { return }
        lastAttemptAt = now
        sharesWithCall = isInCall
        player.sharesWithCall = isInCall
        if !isPrepared {
            guard (try? player.prepare(fileURL: fileURL)) != nil else {
                isInterrupted = true
                return
            }
            isPrepared = true
        }
        playbackStartedAt = now
        // The volume is set first, so the sound never starts at full.
        setVolume(at: now)
        isInterrupted = !player.play()
    }

    private func retry(now: Date) {
        // A clock that moved backwards (elapsed below 0) tries at once instead of waiting for it to catch up.
        if let lastAttemptAt, (0..<Self.retrySeconds).contains(now.timeIntervalSince(lastAttemptAt)) { return }
        start(now: now)
    }

    /// From the alarm time nothing starts. A playing sound fades over what is left of the second, then stops.
    private func fadeOut(now: Date) {
        let end = window.fireDate.addingTimeInterval(AudioLevel.fadeOutSeconds)
        guard playbackStartedAt != nil, !isInterrupted, now < end else {
            stop()
            return
        }
        // Setting the volume would cancel a running fade, so it is set only as the fade starts.
        guard !isFadingOut else { return }
        isFadingOut = true
        setVolume(at: now)
        player.fadeOut(over: end.timeIntervalSince(now))
    }

    private func setVolume(at now: Date) {
        player.volume = AudioLevel.volume(
            at: now, window: window, maxVolume: maxVolume, playbackStartedAt: playbackStartedAt)
    }
}

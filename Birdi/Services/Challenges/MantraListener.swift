import AVFoundation
import BirdiCore
import Foundation
import Speech

// Microphone to finalized text for the Mantra challenge (HS-05), behind a seam so the challenge runs in CI
// against `FakeMantraListener`. Speech is recognized on the device. No audio and no text is kept, written or
// sent: audio goes from the input tap straight into the analyzer, and text exists only inside the event.

enum MantraEvent: Equatable, Sendable {
    /// Text that may still change. It shows that someone is speaking and is never counted.
    case heard(String)
    /// Finalized text of one stretch of speech.
    case final(String)
    /// A ring, a call or a route change took the microphone away.
    case interrupted
    /// The microphone or the recognizer would not start, or stopped with an error.
    case failed
}

@MainActor
protocol MantraListening: AnyObject {
    var onEvent: ((MantraEvent) -> Void)? { get set }
    var isListening: Bool { get }
    /// Starts listening for `phrase`, or reports `.failed`. It never asks for access and never downloads.
    func start(phrase: String) async
    func stop()
}

private struct MantraUnavailable: Error {}

/// The real listener, on `SpeechAnalyzer` and `SpeechTranscriber`.
///
/// Apart from `AudioEngine.swift` this is the only file that configures the audio session. The session is
/// `.playAndRecord` on the speaker, never `.record`, which silences nearly all other output and could mute a
/// backup ring.
@MainActor
final class SpeechMantraListener: MantraListening {
    var onEvent: ((MantraEvent) -> Void)?
    private(set) var isListening = false

    private var isStarting = false
    /// Raised by every `start` and `stop`, so a start that was overtaken gives up after its next wait.
    private var generation = 0
    private var engine: AVAudioEngine?
    private var analyzer: SpeechAnalyzer?
    private var input: AsyncStream<AnalyzerInput>.Continuation?
    private var results: Task<Void, Never>?
    private var observers: [any NSObjectProtocol] = []

    func start(phrase: String) async {
        guard !isListening, !isStarting else { return }
        isStarting = true
        generation += 1
        let current = generation
        do {
            try await open(phrase: phrase, generation: current)
        } catch {
            guard current == generation else { return }
            stop()
            onEvent?(.failed)
        }
    }

    /// Returns without listening when `stop()` overtook it.
    private func open(phrase: String, generation current: Int) async throws {
        guard AVAudioApplication.shared.recordPermission == .granted, SpeechTranscriber.isAvailable else {
            throw MantraUnavailable()
        }
        let wanted = SpeechModel.locale(for: phrase)
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: wanted) else {
            throw MantraUnavailable()
        }
        let transcriber = SpeechModel.transcriber(locale: locale)
        // Never a download here: the alarm may be ringing.
        guard await AssetInventory.status(forModules: [transcriber]) == .installed,
            let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
        else { throw MantraUnavailable() }
        guard current == generation else { return }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)

        let (stream, continuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        self.analyzer = analyzer
        input = continuation
        try await analyzer.start(inputSequence: stream)
        guard current == generation else { return }

        let engine = AVAudioEngine()
        let source = engine.inputNode.outputFormat(forBus: 0)
        guard source.sampleRate > 0, source.channelCount > 0,
            let converter = AVAudioConverter(from: source, to: format)
        else { throw MantraUnavailable() }
        self.engine = engine
        MicrophoneTap(converter: converter, format: format, output: continuation).install(on: engine.inputNode)
        observeSession(engine: engine)
        engine.prepare()
        try engine.start()

        isStarting = false
        isListening = true
        results = Task { [weak self] in
            do {
                for try await result in transcriber.results {
                    guard let self, current == self.generation else { return }
                    let text = String(result.text.characters)
                    self.onEvent?(result.isFinal ? .final(text) : .heard(text))
                }
            } catch {}
            // The recognizer ended on its own.
            self?.end(with: .failed, generation: current)
        }
    }

    func stop() {
        generation += 1
        let wasOpen = analyzer != nil
        isStarting = false
        isListening = false
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        input?.finish()
        input = nil
        results?.cancel()
        results = nil
        if let analyzer {
            Task { await analyzer.cancelAndFinishNow() }
        }
        analyzer = nil
        // Only a session this listener took is given back.
        if wasOpen {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func end(with event: MantraEvent, generation current: Int) {
        guard current == generation else { return }
        stop()
        onEvent?(event)
    }

    private func observeSession(engine: AVAudioEngine) {
        let current = generation
        let center = NotificationCenter.default
        // The older interruption notification, as in `AudioEngine.swift`: the new ones need iOS 27.
        let interruptions = center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: AVAudioSession.sharedInstance(), queue: .main
        ) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard type == AVAudioSession.InterruptionType.began.rawValue else { return }
            MainActor.assumeIsolated { self?.end(with: .interrupted, generation: current) }
        }
        // A route or format change stops the engine.
        let changes = center.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.end(with: .interrupted, generation: current) }
        }
        observers = [interruptions, changes]
    }
}

/// Converts what the microphone hears to the analyzer's format. The tap runs on an audio thread, so this is
/// built and installed away from the main actor. Only that thread touches the converter.
private final class MicrophoneTap: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let format: AVAudioFormat
    private let output: AsyncStream<AnalyzerInput>.Continuation

    init(converter: AVAudioConverter, format: AVAudioFormat, output: AsyncStream<AnalyzerInput>.Continuation) {
        self.converter = converter
        self.format = format
        self.output = output
        converter.primeMethod = .none
    }

    nonisolated func install(on node: AVAudioInputNode) {
        node.installTap(onBus: 0, bufferSize: 4096, format: node.outputFormat(forBus: 0)) { buffer, _ in
            self.feed(buffer)
        }
    }

    private func feed(_ buffer: AVAudioPCMBuffer) {
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up))
        guard capacity > 0, let converted = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
            return
        }
        let pending = PendingBuffer(buffer)
        var error: NSError?
        let status = converter.convert(to: converted, error: &error) { _, inputStatus in
            let next = pending.take()
            inputStatus.pointee = next == nil ? .noDataNow : .haveData
            return next
        }
        guard status != .error, converted.frameLength > 0 else { return }
        output.yield(AnalyzerInput(buffer: converted))
    }
}

/// Hands one buffer to the converter once.
private final class PendingBuffer: @unchecked Sendable {
    private var buffer: AVAudioPCMBuffer?

    init(_ buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }

    func take() -> AVAudioPCMBuffer? {
        defer { buffer = nil }
        return buffer
    }
}

/// A listener driven by hand, for tests and previews. Like the real one it delivers only while listening.
@MainActor
final class FakeMantraListener: MantraListening {
    var onEvent: ((MantraEvent) -> Void)?
    private(set) var isListening = false
    /// True plays a microphone that will not start.
    var failsToStart = false
    private(set) var startedPhrases: [String] = []

    nonisolated init() {}

    func start(phrase: String) async {
        guard !isListening else { return }
        startedPhrases.append(phrase)
        guard !failsToStart else {
            onEvent?(.failed)
            return
        }
        isListening = true
    }

    func stop() {
        isListening = false
    }

    func emit(_ event: MantraEvent) {
        guard isListening else { return }
        if event == .interrupted || event == .failed {
            isListening = false
        }
        onEvent?(event)
    }
}

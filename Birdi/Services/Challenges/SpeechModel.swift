import BirdiCore
import Foundation
import Observation
import Speech

// Whether Mantra works on this phone (HS-05): the device, the language and the downloaded model, behind a seam
// so the editor and the ring are tested without the Speech framework. Only `install` ever downloads, and only
// the editor calls it: never while an alarm rings.

enum SpeechModelState: Equatable, Sendable {
    /// Not checked yet since launch, and nothing else. It is never a reason to call Mantra unavailable.
    case unknown
    case unsupportedDevice
    case unsupportedLanguage
    case notInstalled
    /// The share done, or nil while the size is unknown.
    case downloading(Double?)
    case failed
    case ready
}

@MainActor
protocol SpeechModelProviding: AnyObject {
    var state: SpeechModelState { get }
    /// Checks again. The system may drop a model it has not used, so callers refresh on every foreground.
    func refresh(phrase: String) async
    /// Downloads the model when it is missing.
    func install(phrase: String) async
}

/// The calls into the Speech framework, so tests can answer them.
struct SpeechSystem {
    var isAvailable: @MainActor () -> Bool
    var supportedLocale: @MainActor (Locale) async -> Locale?
    var status: @MainActor (Locale) async -> AssetInventory.Status
    var download: @MainActor (Locale, @escaping @MainActor @Sendable (Double) -> Void) async throws -> Void

    static var live: SpeechSystem {
        SpeechSystem(
            isAvailable: { SpeechTranscriber.isAvailable },
            supportedLocale: { await SpeechTranscriber.supportedLocale(equivalentTo: $0) },
            status: { await AssetInventory.status(forModules: [SpeechModel.transcriber(locale: $0)]) },
            download: { try await downloadModel(locale: $0, report: $1) })
    }

    /// The system keeps the model after this, also for later launches. Nil means there is nothing to fetch.
    private nonisolated static func downloadModel(
        locale: Locale, report: @escaping @MainActor @Sendable (Double) -> Void
    ) async throws {
        let transcriber = SpeechModel.transcriber(locale: locale)
        guard let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) else {
            return
        }
        let progress = request.progress
        let watch = Task { @MainActor in
            while !Task.isCancelled {
                report(progress.fractionCompleted)
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
        defer { watch.cancel() }
        try await request.downloadAndInstall()
    }
}

/// The real model. It lives as long as the app, so a download goes on after the editor closes.
@MainActor
@Observable
final class SpeechModel: SpeechModelProviding {
    private(set) var state = SpeechModelState.unknown

    @ObservationIgnored private let system: SpeechSystem
    @ObservationIgnored private var check: Task<SpeechModelState, Never>?
    @ObservationIgnored private var isInstalling = false

    init(system: SpeechSystem = .live) {
        self.system = system
    }

    private var isDownloading: Bool {
        guard case .downloading = state else { return false }
        return isInstalling
    }

    func refresh(phrase: String) async {
        guard !isDownloading else { return }
        // Two calls at once share one check.
        if let check {
            _ = await check.value
            return
        }
        let locale = Self.locale(for: phrase)
        let task = Task {
            let found = await inspect(locale).state
            // A download that started meanwhile owns the state. A failed one stays shown until it is installed.
            if !isDownloading, !(state == .failed && found == .notInstalled) {
                state = found
            }
            check = nil
            return found
        }
        check = task
        _ = await task.value
    }

    func install(phrase: String) async {
        guard !isInstalling else { return }
        isInstalling = true
        defer { isInstalling = false }
        let (found, locale) = await inspect(Self.locale(for: phrase))
        guard let locale, found != .ready, found != .unsupportedDevice else {
            state = found
            return
        }
        state = .downloading(nil)
        do {
            try await system.download(locale) { [weak self] fraction in
                guard let self, self.isDownloading else { return }
                self.state = .downloading(fraction)
            }
            state = await inspect(locale).state == .ready ? .ready : .failed
        } catch {
            state = .failed
        }
    }

    /// The state for `locale` now, and the locale the transcriber would use.
    private func inspect(_ locale: Locale) async -> (state: SpeechModelState, locale: Locale?) {
        guard system.isAvailable() else { return (.unsupportedDevice, nil) }
        guard let supported = await system.supportedLocale(locale) else { return (.unsupportedLanguage, nil) }
        let status = await system.status(supported)
        return (Self.state(isAvailable: true, supportedLocale: supported, status: status), supported)
    }

    static func state(
        isAvailable: Bool, supportedLocale: Locale?, status: AssetInventory.Status
    ) -> SpeechModelState {
        guard isAvailable else { return .unsupportedDevice }
        guard supportedLocale != nil else { return .unsupportedLanguage }
        switch status {
        case .installed: return .ready
        case .downloading: return .downloading(nil)
        default: return .notInstalled
        }
    }

    /// The default phrase is English, whatever the device is set to. A phrase of the user's own is heard in the
    /// device language.
    static func locale(for phrase: String, current: Locale = .current) -> Locale {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed == HeavySleeperConfig.defaultPhrase ? Locale(identifier: "en_US") : current
    }

    /// The one transcriber setup, so the model that is checked and downloaded is the one that listens.
    nonisolated static func transcriber(locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(
            locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
    }
}

/// A model that answers as told, for tests and previews.
@MainActor
@Observable
final class FakeSpeechModel: SpeechModelProviding {
    private(set) var state = SpeechModelState.unknown
    /// Every state an `install` went through.
    private(set) var history: [SpeechModelState] = []
    private(set) var refreshes = 0
    /// What a `refresh` finds.
    var refreshResult = SpeechModelState.ready
    /// True keeps `refresh` waiting until `answerRefresh()`.
    var holdsRefresh = false
    var installFails = false
    @ObservationIgnored private var held: [CheckedContinuation<Void, Never>] = []
    @ObservationIgnored private var isInstalling = false

    nonisolated init() {}

    func refresh(phrase: String) async {
        refreshes += 1
        if holdsRefresh {
            await withCheckedContinuation { held.append($0) }
        }
        state = refreshResult
    }

    func answerRefresh() {
        holdsRefresh = false
        held.forEach { $0.resume() }
        held = []
    }

    func install(phrase: String) async {
        guard !isInstalling else { return }
        isInstalling = true
        defer { isInstalling = false }
        for next in [.downloading(nil), .downloading(0.4), installFails ? .failed : .ready] as [SpeechModelState] {
            state = next
            history.append(next)
            await Task.yield()
        }
    }
}

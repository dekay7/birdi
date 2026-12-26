import BirdiCore
import Observation
import SwiftUI

/// What happens when a challenge is chosen in the editor (HS-05, HS-07, HS-11), testable without a view. Access
/// is asked for and the speech model downloaded here, the evening before, so nothing has to be asked at the
/// ring.
@MainActor
@Observable
final class HeavySleeperEditorModel {
    enum Notice: Equatable {
        case microphoneDenied, cameraDenied, microphoneOffLater, cameraOffLater
        case speechDownloading(Double?)
        case speechFailed, speechReady, mantraUnsupportedDevice, mantraUnsupportedLanguage
    }

    /// What the state row says, or nil. The speech states follow the model, so the progress moves by itself.
    var notice: Notice? {
        if let fixed { return fixed }
        guard showsSpeech else { return nil }
        switch environment.speechModel.state {
        case .downloading(let fraction): return .speechDownloading(fraction)
        case .failed: return .speechFailed
        case .ready: return .speechReady
        case .unknown, .notInstalled, .unsupportedDevice, .unsupportedLanguage: return nil
        }
    }

    private var fixed: Notice?
    private var showsSpeech = false
    /// Set while the model itself has just moved the picker to Tap, so the change it causes keeps the notice.
    @ObservationIgnored private var movedToTap = false
    @ObservationIgnored private let environment: ChallengeEnvironment

    init(environment: ChallengeEnvironment) {
        self.environment = environment
    }

    /// A saved alarm was opened. Nothing is asked for, and the saved choice stays.
    func opened(with config: HeavySleeperConfig) async {
        await check(config)
    }

    /// Birdi came to the front again: access may have changed in iOS Settings, and the system may have dropped
    /// the speech model.
    func becameActive(_ config: HeavySleeperConfig) async {
        switch fixed {
        case .microphoneDenied where environment.permissions.status(.microphone) == .authorized,
            .cameraDenied where environment.permissions.status(.camera) == .authorized:
            fixed = nil
        default:
            break
        }
        await check(config)
    }

    /// The user chose `type`. This is the only moment, with the photo picker switch, at which iOS is asked.
    func typeChanged(to type: ChallengeType, draft: Binding<AlarmDraft>) async {
        if type == .tap, movedToTap {
            movedToTap = false
            return
        }
        movedToTap = false
        fixed = nil
        showsSpeech = false
        switch type {
        case .shake, .tap:
            break
        case .mantra:
            let access = await environment.permissions.request(.microphone)
            // The answer may arrive after another choice (T-03-20).
            guard draft.wrappedValue.heavySleeper.challengeType == .mantra else { return }
            guard access == .authorized else {
                moveToTap(draft, .microphoneDenied)
                return
            }
            await prepareSpeech(draft)
        case .photoHunt:
            await askForCamera(draft)
        }
    }

    func photoPickerChanged(to usesPicker: Bool, draft: Binding<AlarmDraft>) async {
        fixed = nil
        if !usesPicker { await askForCamera(draft) }
    }

    /// The second button after the camera was refused.
    func usePhotoPicker(draft: Binding<AlarmDraft>) {
        fixed = nil
        movedToTap = false
        draft.wrappedValue.heavySleeper.usePrivacyPhotoPicker = true
        draft.wrappedValue.heavySleeper.challengeType = .photoHunt
    }

    func retryDownload(phrase: String) async {
        fixed = nil
        showsSpeech = true
        await environment.speechModel.install(phrase: phrase)
    }

    private func askForCamera(_ draft: Binding<AlarmDraft>) async {
        func needsCamera() -> Bool {
            let config = draft.wrappedValue.heavySleeper
            return config.challengeType == .photoHunt && !config.usePrivacyPhotoPicker
        }
        guard needsCamera() else { return }
        let access = await environment.permissions.request(.camera)
        guard needsCamera(), access != .authorized else { return }
        moveToTap(draft, .cameraDenied)
    }

    private func prepareSpeech(_ draft: Binding<AlarmDraft>) async {
        let phrase = draft.wrappedValue.heavySleeper.normalized().mantraPhrase
        showsSpeech = true
        await environment.speechModel.refresh(phrase: phrase)
        guard draft.wrappedValue.heavySleeper.challengeType == .mantra else { return }
        switch environment.speechModel.state {
        case .unsupportedDevice: moveToTap(draft, .mantraUnsupportedDevice)
        case .unsupportedLanguage: moveToTap(draft, .mantraUnsupportedLanguage)
        case .notInstalled: await environment.speechModel.install(phrase: phrase)
        case .unknown, .downloading, .failed, .ready: break
        }
    }

    private func moveToTap(_ draft: Binding<AlarmDraft>, _ notice: Notice) {
        showsSpeech = false
        fixed = notice
        movedToTap = true
        draft.wrappedValue.heavySleeper.challengeType = .tap
    }

    /// The state of a saved choice. It asks for nothing and never changes the draft.
    private func check(_ config: HeavySleeperConfig) async {
        guard config.isEnabled else { return }
        switch config.challengeType {
        case .shake, .tap:
            break
        case .mantra:
            switch environment.permissions.status(.microphone) {
            case .denied:
                showsSpeech = false
                fixed = .microphoneOffLater
            case .notDetermined:
                fixed = nil
            case .authorized:
                fixed = nil
                showsSpeech = true
                let phrase = config.normalized().mantraPhrase
                await environment.speechModel.refresh(phrase: phrase)
                switch environment.speechModel.state {
                case .unsupportedDevice: fixed = .mantraUnsupportedDevice
                case .unsupportedLanguage: fixed = .mantraUnsupportedLanguage
                case .notInstalled: await environment.speechModel.install(phrase: phrase)
                case .unknown, .downloading, .failed, .ready: break
                }
            }
        case .photoHunt:
            let isOff = !config.usePrivacyPhotoPicker && environment.permissions.status(.camera) == .denied
            fixed = isOff ? .cameraOffLater : nil
        }
    }
}

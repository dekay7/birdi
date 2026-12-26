import BirdiCore
import Observation
import SwiftUI

/// What happens when a challenge is chosen in the editor (HS-05, HS-07, HS-11).
@MainActor
@Observable
final class HeavySleeperEditorModel {
    enum Notice: Equatable {
        case microphoneDenied, cameraDenied, microphoneOffLater, cameraOffLater
        case speechDownloading(Double?)
        case speechFailed, speechReady, mantraUnsupportedDevice, mantraUnsupportedLanguage
    }

    private(set) var notice: Notice?

    init(environment: ChallengeEnvironment) {}

    func opened(with config: HeavySleeperConfig) async {}
    func becameActive(_ config: HeavySleeperConfig) async {}
    func typeChanged(to type: ChallengeType, draft: Binding<AlarmDraft>) async {}
    func photoPickerChanged(to usesPicker: Bool, draft: Binding<AlarmDraft>) async {}
    func usePhotoPicker(draft: Binding<AlarmDraft>) {}
    func retryDownload(phrase: String) async {}
}

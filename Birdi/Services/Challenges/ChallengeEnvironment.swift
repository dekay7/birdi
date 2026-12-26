import Foundation

/// Every hardware seam of the challenges in one value. The defaults are fakes, so a test run never asks for
/// access, opens the camera or the microphone, or downloads anything; only `AppServices.live()` uses `live()`.
struct ChallengeEnvironment {
    var permissions: any ChallengePermissionReading = FakeChallengePermissions()
    /// One object for the whole app, so a download goes on after the editor closes.
    var speechModel: any SpeechModelProviding = FakeSpeechModel()
    var makeShakeSource: @MainActor () -> any ShakeSampling = { FakeShakeSource() }
    var makeMantraListener: @MainActor () -> any MantraListening = { FakeMantraListener() }
    var makeCamera: @MainActor () -> any CameraProviding = { FakeCamera() }
    var classifier: any PhotoClassifying = FakePhotoClassifier()
    /// How challenge timers wait. The default returns at once.
    var sleep: WakeUpPromptCoordinator.Sleeper = { _ in }

    @MainActor
    static func live() -> ChallengeEnvironment {
        ChallengeEnvironment(
            permissions: SystemChallengePermissions(),
            speechModel: SpeechModel(),
            makeShakeSource: { CoreMotionShakeSource() },
            makeMantraListener: { SpeechMantraListener() },
            makeCamera: { CaptureCamera() },
            classifier: VisionPhotoClassifier(),
            sleep: WakeUpPromptCoordinator.systemSleep
        )
    }
}

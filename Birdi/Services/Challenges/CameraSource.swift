import AVFoundation
import SwiftUI
import UIKit

// The live camera of Photo Hunt behind a seam (HS-06), so the challenge runs in CI against `FakeCamera`. A photo
// is returned as `Data` in memory and nothing here keeps or saves it (HS-07). A camera that is missing, busy or
// slow ends in `.failed`, never in an endless wait. Starting never asks for access.

enum CameraState: Equatable, Sendable {
    case idle
    case starting
    case running
    case failed
}

enum CameraError: Error, Equatable {
    case notRunning
    /// The camera was stopped or failed before the photo arrived.
    case stopped
    case noPhoto
}

@MainActor
protocol CameraProviding: AnyObject {
    var state: CameraState { get }
    var hasLight: Bool { get }
    var isLightOn: Bool { get }
    /// Ends in `.running` or `.failed`. Calling it again after a failure tries again.
    func start() async
    func takePhoto() async throws -> Data
    func setLight(_ on: Bool)
    func stop()
    func makePreview() -> AnyView
}

/// The calls into the capture hardware, so the camera's rules are tested without one.
@MainActor
protocol CameraHardware: AnyObject {
    /// Called when a running camera is interrupted or stops with an error.
    var onFailure: (@MainActor () -> Void)? { get set }
    var hasLight: Bool { get }
    /// False when there is no camera, no access, or it will not run.
    func start() async -> Bool
    func capture() async throws -> Data
    func setLight(_ on: Bool)
    func stop()
    func makePreview() -> AnyView
}

/// The device's back camera.
@MainActor
@Observable
final class CaptureCamera: CameraProviding {
    static let startLimit = Duration.seconds(5)

    private(set) var state = CameraState.idle
    private(set) var isLightOn = false

    @ObservationIgnored private let hardware: any CameraHardware
    @ObservationIgnored private let sleep: @MainActor (Duration) async -> Void
    /// Raised by every `start`, `stop` and failure, so late answers are told apart.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var starting: CheckedContinuation<Bool, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?

    init(
        hardware: any CameraHardware,
        sleep: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.hardware = hardware
        self.sleep = sleep
        hardware.onFailure = { [weak self] in self?.failed() }
    }

    convenience init() {
        self.init(hardware: CaptureSessionHardware())
    }

    var hasLight: Bool { hardware.hasLight }

    func start() async {
        guard state == .idle || state == .failed else { return }
        generation += 1
        let current = generation
        state = .starting
        let didStart = await withCheckedContinuation { continuation in
            starting = continuation
            Task {
                let answer = await hardware.start()
                // An answer nobody waits for any more must not leave the camera on.
                if current != generation || starting == nil {
                    if answer, state != .running, state != .starting { hardware.stop() }
                } else {
                    finishStart(answer)
                }
            }
            timer = Task {
                await sleep(Self.startLimit)
                if !Task.isCancelled, current == generation { finishStart(false) }
            }
        }
        guard current == generation else { return }
        state = didStart ? .running : .failed
        if !didStart { hardware.stop() }
    }

    private func finishStart(_ didStart: Bool) {
        timer?.cancel()
        timer = nil
        starting?.resume(returning: didStart)
        starting = nil
    }

    func takePhoto() async throws -> Data {
        guard state == .running else { throw CameraError.notRunning }
        let current = generation
        let data = try await hardware.capture()
        guard current == generation, state == .running else { throw CameraError.stopped }
        return data
    }

    func setLight(_ on: Bool) {
        guard hasLight, !on || state == .running else { return }
        hardware.setLight(on)
        isLightOn = on
    }

    func stop() {
        shutDown(as: .idle)
    }

    private func failed() {
        guard state == .running || state == .starting else { return }
        shutDown(as: .failed)
    }

    private func shutDown(as next: CameraState) {
        generation += 1
        finishStart(false)
        setLight(false)
        hardware.stop()
        state = next
    }

    func makePreview() -> AnyView {
        hardware.makePreview()
    }
}

/// One capture session with the back wide camera. The session is started, stopped and configured on a queue of
/// its own, because those calls block.
@MainActor
final class CaptureSessionHardware: CameraHardware {
    var onFailure: (@MainActor () -> Void)?

    private let box = SessionBox()
    private var observers: [any NSObjectProtocol] = []

    var hasLight: Bool { SessionBox.camera?.hasTorch ?? false }

    func start() async -> Bool {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized, SessionBox.camera != nil else {
            return false
        }
        observe()
        return await box.start()
    }

    func capture() async throws -> Data {
        try await box.capture()
    }

    func setLight(_ on: Bool) {
        box.setLight(on)
    }

    func stop() {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
        box.stop()
    }

    func makePreview() -> AnyView {
        AnyView(CameraPreview(box: box))
    }

    private func observe() {
        guard observers.isEmpty else { return }
        observers = [AVCaptureSession.wasInterruptedNotification, AVCaptureSession.runtimeErrorNotification].map {
            NotificationCenter.default.addObserver(forName: $0, object: box.session, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated { self?.onFailure?() }
            }
        }
    }
}

/// The session and its output. Everything that changes them runs on `queue`.
private final class SessionBox: @unchecked Sendable {
    static var camera: AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
    }

    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "birdi.camera")
    private var isConfigured = false
    private var pending: [PhotoReceiver] = []
    /// Set by the preview, which knows how the screen is turned.
    private var captureAngle: CGFloat?

    func start() async -> Bool {
        await withCheckedContinuation { continuation in
            queue.async {
                guard self.configure() else {
                    continuation.resume(returning: false)
                    return
                }
                self.session.startRunning()
                continuation.resume(returning: self.session.isRunning)
            }
        }
    }

    private func configure() -> Bool {
        guard !isConfigured else { return true }
        guard let camera = Self.camera, let input = try? AVCaptureDeviceInput(device: camera) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        guard session.canAddInput(input), session.canAddOutput(output) else { return false }
        session.addInput(input)
        session.addOutput(output)
        isConfigured = true
        return true
    }

    func capture() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                guard self.session.isRunning else {
                    continuation.resume(throwing: CameraError.notRunning)
                    return
                }
                if let angle = self.captureAngle, let connection = self.output.connection(with: .video),
                    connection.isVideoRotationAngleSupported(angle)
                {
                    connection.videoRotationAngle = angle
                }
                let receiver = PhotoReceiver(continuation)
                self.pending.append(receiver)
                self.output.capturePhoto(with: AVCapturePhotoSettings(), delegate: receiver)
            }
        }
    }

    func rotate(captureTo angle: CGFloat) {
        queue.async { self.captureAngle = angle }
    }

    func setLight(_ on: Bool) {
        queue.async {
            guard let camera = Self.camera, camera.hasTorch, (try? camera.lockForConfiguration()) != nil else {
                return
            }
            camera.torchMode = on && camera.isTorchModeSupported(.on) ? .on : .off
            camera.unlockForConfiguration()
        }
    }

    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
            // A stopped session may never call its delegates.
            self.pending.forEach { $0.finish(.failure(CameraError.stopped)) }
            self.pending = []
        }
    }
}

/// Receives one photo and resumes its caller exactly once.
private final class PhotoReceiver: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Data, any Error>?

    init(_ continuation: CheckedContinuation<Data, any Error>) {
        self.continuation = continuation
    }

    func finish(_ result: Result<Data, any Error>) {
        lock.lock()
        let waiting = continuation
        continuation = nil
        lock.unlock()
        waiting?.resume(with: result)
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?
    ) {
        if let error {
            finish(.failure(error))
        } else if let data = photo.fileDataRepresentation() {
            finish(.success(data))
        } else {
            finish(.failure(CameraError.noPhoto))
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: (any Error)?
    ) {
        finish(.failure(error ?? CameraError.noPhoto))
    }
}

/// The live picture, upright in every orientation of the screen.
private struct CameraPreview: UIViewRepresentable {
    let box: SessionBox

    func makeUIView(context: Context) -> CameraPreviewView {
        CameraPreviewView(box: box)
    }

    func updateUIView(_ view: CameraPreviewView, context: Context) {}
}

private final class CameraPreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    private var coordinator: AVCaptureDevice.RotationCoordinator?
    private var observations: [NSKeyValueObservation] = []

    init(box: SessionBox) {
        super.init(frame: .zero)
        backgroundColor = .black
        guard let layer = layer as? AVCaptureVideoPreviewLayer else { return }
        layer.session = box.session
        layer.videoGravity = .resizeAspectFill
        guard let camera = SessionBox.camera else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: camera, previewLayer: layer)
        self.coordinator = coordinator
        observations = [
            coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) {
                [weak self] _, change in
                guard let angle = change.newValue else { return }
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.turn(to: angle) } }
            },
            coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.initial, .new]) {
                _, change in
                guard let angle = change.newValue else { return }
                box.rotate(captureTo: angle)
            },
        ]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not used")
    }

    /// The layer has no connection until the session is configured, so this also runs on every layout.
    private func turn(to angle: CGFloat) {
        guard let connection = (layer as? AVCaptureVideoPreviewLayer)?.connection,
            connection.isVideoRotationAngleSupported(angle)
        else { return }
        connection.videoRotationAngle = angle
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if let coordinator {
            turn(to: coordinator.videoRotationAngleForHorizonLevelPreview)
        }
    }
}

/// A camera that answers as told, for tests and previews.
@MainActor
@Observable
final class FakeCamera: CameraProviding {
    private(set) var state = CameraState.idle
    private(set) var isLightOn = false
    var hasLight = true
    /// What `takePhoto()` returns.
    var photo = Data()
    var failsToStart = false

    nonisolated init() {}

    func start() async {
        state = failsToStart ? .failed : .running
    }

    func takePhoto() async throws -> Data {
        guard state == .running else { throw CameraError.notRunning }
        return photo
    }

    func setLight(_ on: Bool) {
        isLightOn = on && hasLight && state == .running
    }

    func stop() {
        isLightOn = false
        state = .idle
    }

    func makePreview() -> AnyView {
        AnyView(Color.gray)
    }
}

import AVFoundation
import Foundation

// Camera and microphone access behind a seam (HS-11), for Photo Hunt and Mantra. Reading never shows a prompt,
// and iOS is only asked when it has not asked before. Birdi asks for nothing else: speech recognition on the
// device needs no permission of its own, and raw accelerometer data needs none either.

enum ChallengeAccess: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied

    /// Restricted, and a value this build does not know, count as denied, which leads to Tap.
    init(camera status: AVAuthorizationStatus) {
        switch status {
        case .authorized: self = .authorized
        case .notDetermined: self = .notDetermined
        default: self = .denied
        }
    }

    init(microphone permission: AVAudioApplication.recordPermission) {
        switch permission {
        case .granted: self = .authorized
        case .undetermined: self = .notDetermined
        default: self = .denied
        }
    }
}

enum ChallengeResource: Hashable, Sendable {
    case camera
    case microphone
}

@MainActor
protocol ChallengePermissionReading: AnyObject {
    /// The access now. Never shows a prompt.
    func status(_ resource: ChallengeResource) -> ChallengeAccess
    /// Asks iOS when it has not asked before, and otherwise returns the answer already given.
    func request(_ resource: ChallengeResource) async -> ChallengeAccess
}

/// The real access, from AVFoundation. The two closures are the system calls, so tests can count them.
@MainActor
final class SystemChallengePermissions: ChallengePermissionReading {
    private let read: @MainActor (ChallengeResource) -> ChallengeAccess
    private let ask: @MainActor (ChallengeResource) async -> Bool

    init(
        read: @escaping @MainActor (ChallengeResource) -> ChallengeAccess = {
            SystemChallengePermissions.systemStatus($0)
        },
        ask: @escaping @MainActor (ChallengeResource) async -> Bool = {
            await SystemChallengePermissions.systemRequest($0)
        }
    ) {
        self.read = read
        self.ask = ask
    }

    func status(_ resource: ChallengeResource) -> ChallengeAccess {
        read(resource)
    }

    func request(_ resource: ChallengeResource) async -> ChallengeAccess {
        let current = read(resource)
        guard current == .notDetermined else { return current }
        return await ask(resource) ? .authorized : .denied
    }

    private static func systemStatus(_ resource: ChallengeResource) -> ChallengeAccess {
        switch resource {
        case .camera: ChallengeAccess(camera: AVCaptureDevice.authorizationStatus(for: .video))
        case .microphone: ChallengeAccess(microphone: AVAudioApplication.shared.recordPermission)
        }
    }

    private static func systemRequest(_ resource: ChallengeResource) async -> Bool {
        switch resource {
        case .camera: await AVCaptureDevice.requestAccess(for: .video)
        case .microphone: await AVAudioApplication.requestRecordPermission()
        }
    }
}

/// In-memory access used by tests and previews. `answers` is what the person would tap; nothing answered means
/// no. `requested` records every call, so a test can show that nothing asked.
@MainActor
final class FakeChallengePermissions: ChallengePermissionReading {
    var statuses: [ChallengeResource: ChallengeAccess] = [:]
    var answers: [ChallengeResource: ChallengeAccess] = [:]
    private(set) var requested: [ChallengeResource] = []

    nonisolated init() {}

    func status(_ resource: ChallengeResource) -> ChallengeAccess {
        statuses[resource] ?? .notDetermined
    }

    func request(_ resource: ChallengeResource) async -> ChallengeAccess {
        requested.append(resource)
        guard status(resource) == .notDetermined else { return status(resource) }
        let answer = answers[resource] ?? .denied
        statuses[resource] = answer
        return answer
    }
}

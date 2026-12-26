import AVFoundation
import Foundation

// Camera and microphone access behind a seam (HS-11). Stub: the system calls follow.

enum ChallengeAccess: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied

    init(camera status: AVAuthorizationStatus) {
        self = .notDetermined
    }

    init(microphone permission: AVAudioApplication.recordPermission) {
        self = .notDetermined
    }
}

enum ChallengeResource: Hashable, Sendable {
    case camera
    case microphone
}

@MainActor
protocol ChallengePermissionReading: AnyObject {
    func status(_ resource: ChallengeResource) -> ChallengeAccess
    func request(_ resource: ChallengeResource) async -> ChallengeAccess
}

@MainActor
final class SystemChallengePermissions: ChallengePermissionReading {
    init(
        read: @escaping @MainActor (ChallengeResource) -> ChallengeAccess,
        ask: @escaping @MainActor (ChallengeResource) async -> Bool
    ) {}

    func status(_ resource: ChallengeResource) -> ChallengeAccess { .notDetermined }

    func request(_ resource: ChallengeResource) async -> ChallengeAccess { .notDetermined }
}

@MainActor
final class FakeChallengePermissions: ChallengePermissionReading {
    var answers: [ChallengeResource: ChallengeAccess] = [:]
    private(set) var requested: [ChallengeResource] = []

    func status(_ resource: ChallengeResource) -> ChallengeAccess { .notDetermined }

    func request(_ resource: ChallengeResource) async -> ChallengeAccess { .notDetermined }
}

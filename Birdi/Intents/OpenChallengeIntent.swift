import AppIntents
import Foundation
import Observation

/// The "Open challenge" button on the alert of a Heavy Sleeper alarm (HS-13). It brings Birdi to the front and
/// leaves a request there. By itself it stops, cancels and completes nothing.
struct OpenChallengeIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Open challenge"
    static let isDiscoverable = false
    static var supportedModes: IntentModes { .foreground(.immediate) }

    @Parameter(title: "Alarm ID") var alarmID: String

    init() {
        alarmID = ""
    }

    init(alarmID: UUID) {
        self.alarmID = alarmID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        ChallengeLaunch.shared.requested(alarmID)
        return .result()
    }
}

/// Keeps the button's request until Birdi reads it. `perform()` can run before the first scene, when no view reads
/// the services yet, so this holds no services and calls nothing. The id is only a hint: the HS-14 rule decides
/// what appears.
@MainActor
@Observable
final class ChallengeLaunch {
    static let shared = ChallengeLaunch()

    private(set) var requestedAlarmKitID: UUID?
    private(set) var requestCount = 0

    /// A later request replaces an earlier one. An id that does not parse is dropped, but the request still counts,
    /// because the person did ask for Birdi.
    func requested(_ rawID: String) {
        requestedAlarmKitID = UUID(uuidString: rawID)
        requestCount += 1
    }

    /// The latest id, once.
    func take() -> UUID? {
        defer { requestedAlarmKitID = nil }
        return requestedAlarmKitID
    }
}

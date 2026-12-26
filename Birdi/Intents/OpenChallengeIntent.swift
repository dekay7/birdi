import AppIntents
import Foundation
import Observation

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

@MainActor
@Observable
final class ChallengeLaunch {
    static let shared = ChallengeLaunch()

    private(set) var requestedAlarmKitID: UUID?
    private(set) var requestCount = 0

    func requested(_ rawID: String) {}

    func take() -> UUID? { nil }
}

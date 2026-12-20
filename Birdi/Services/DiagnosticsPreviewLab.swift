import BirdiCore
import Foundation
import Observation
import UserNotifications

/// The state behind Settings, Diagnostics, Previews and tests (CHK-02, SCHED-03, SCHED-07).
///
/// A preview never touches real data. This class holds the screen's own state, talks to the world only through
/// the `PreviewNotifier` seam (which cannot ask for permission) and keeps the last answer to a preview
/// notification in UserDefaults, because tapping a button on a notification while Birdi is closed starts Birdi
/// in the background, and the screen is opened later in a process that may be new. Guard 12 in
/// `scripts/check_guards.sh` keeps this file away from everything real (T-01-50).
@MainActor
@Observable
final class DiagnosticsPreviewLab {
    static let responseKey = "birdi.previewResponse.v1"

    /// What the last send of the test "Are you up?" notification did, in words.
    private(set) var notificationStatus: String?

    /// The last button tapped on a preview notification, with its time. Nil until one is tapped.
    var lastResponse: String? {
        guard let response else { return nil }
        return response.result.stampedLine(at: response.at, calendar: calendar(), locale: locale)
    }

    private struct StoredResponse {
        let result: PreviewResult
        let at: Date
    }

    private var response: StoredResponse?

    @ObservationIgnored private let notifier: any PreviewNotifier
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private let locale: Locale

    init(
        notifier: any PreviewNotifier,
        defaults: UserDefaults,
        now: @escaping () -> Date,
        calendar: @escaping () -> Calendar,
        locale: Locale = .autoupdatingCurrent
    ) {
        self.notifier = notifier
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
        self.locale = locale
        self.response = Self.readResponse(defaults)
    }

    // MARK: The test "Are you up?" notification

    /// Sends the test notification in a few seconds, when notifications are already allowed. It never asks.
    func sendWakeUpCheckPreview() async {
        clearResponse()
        notificationStatus = nil
        let outcome: PreviewSendOutcome
        switch await notifier.authorization() {
        case .authorized:
            let preview = WakeUpCheckPreview(
                id: DiagnosticsPreview.wakeUpCheckNotificationID,
                title: DiagnosticsPreview.notificationTitle,
                body: DiagnosticsPreview.notificationBody,
                payload: WakeUpCheckPayload(alarmID: DiagnosticsPreview.alarmID, originalFireDate: now()),
                delay: TimeInterval(DiagnosticsPreview.notificationDelaySeconds)
            )
            do {
                try await notifier.sendWakeUpCheckPreview(preview)
                outcome = .sentAfter(seconds: DiagnosticsPreview.notificationDelaySeconds)
            } catch {
                outcome = .failed(error.localizedDescription)
            }
        case .denied:
            outcome = .notificationsOff
        case .notDetermined:
            outcome = .notificationsNotAllowedYet
        }
        notificationStatus = outcome.text
    }

    /// Records the button tapped on a preview notification. The delegate calls this for a response that
    /// carries the preview's sentinel alarm ID, and nothing else happens for it. An action Birdi does not know
    /// is ignored.
    func recordResponse(actionIdentifier: String) {
        let result: PreviewResult
        switch actionIdentifier {
        case UserNotificationsCheckNotifier.imUpActionIdentifier: result = .notificationImUp
        case UserNotificationsCheckNotifier.notYetActionIdentifier: result = .notificationNotYet
        case UNNotificationDefaultActionIdentifier: result = .notificationOpened
        default: return
        }
        let at = now()
        response = StoredResponse(result: result, at: at)
        defaults.set(
            ["result": result.rawValue, "at": at.timeIntervalSince1970] as [String: Any],
            forKey: Self.responseKey
        )
    }

    private func clearResponse() {
        response = nil
        defaults.removeObject(forKey: Self.responseKey)
    }

    /// A stored value that does not decode counts as none (T-01-36 style).
    private static func readResponse(_ defaults: UserDefaults) -> StoredResponse? {
        guard
            let stored = defaults.dictionary(forKey: responseKey),
            let name = stored["result"] as? String,
            let result = PreviewResult(rawValue: name),
            let epoch = stored["at"] as? Double,
            epoch.isFinite, epoch > 0
        else { return nil }
        return StoredResponse(result: result, at: Date(timeIntervalSince1970: epoch))
    }
}

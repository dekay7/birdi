import BirdiCore
import Foundation
import Observation
import UIKit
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

    /// What the last press in the prompt preview was.
    private(set) var promptResult: String?

    /// What the last send of the test "Time zone changed" notification did, in words.
    private(set) var timeZoneStatus: String?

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
    @ObservationIgnored private let refreshLog: RefreshLog
    @ObservationIgnored private let backgroundRefreshStatus: @MainActor () -> BackgroundRefreshAvailability

    /// `refreshLog` defaults to one over `defaults`, and the status reader to "not known", so a test that does
    /// not care about the Background refresh block builds the lab as before.
    init(
        notifier: any PreviewNotifier,
        defaults: UserDefaults,
        now: @escaping () -> Date,
        calendar: @escaping () -> Calendar,
        locale: Locale = .autoupdatingCurrent,
        refreshLog: RefreshLog? = nil,
        backgroundRefreshStatus: @escaping @MainActor () -> BackgroundRefreshAvailability = { .unknown }
    ) {
        self.notifier = notifier
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
        self.locale = locale
        self.refreshLog = refreshLog ?? RefreshLog(defaults: defaults)
        self.backgroundRefreshStatus = backgroundRefreshStatus
        self.response = Self.readResponse(defaults)
    }

    // MARK: The test "Are you up?" notification

    /// Sends the test notification in a few seconds, when notifications are already allowed. It never asks.
    func sendWakeUpCheckPreview() async {
        clearResponse()
        notificationStatus = nil
        let preview = WakeUpCheckPreview(
            id: DiagnosticsPreview.wakeUpCheckNotificationID,
            title: DiagnosticsPreview.notificationTitle,
            body: DiagnosticsPreview.notificationBody,
            payload: WakeUpCheckPayload(alarmID: DiagnosticsPreview.alarmID, originalFireDate: now()),
            delay: TimeInterval(DiagnosticsPreview.notificationDelaySeconds)
        )
        let outcome = await send(success: .sentAfter(seconds: DiagnosticsPreview.notificationDelaySeconds)) {
            try await self.notifier.sendWakeUpCheckPreview(preview)
        }
        notificationStatus = outcome.text
    }

    /// Sends the test "Time zone changed" notification now, when notifications are already allowed.
    func sendTimeZonePreview() async {
        timeZoneStatus = nil
        let text = DiagnosticsPreview.timeZoneNotificationText(now: now(), calendar: calendar(), locale: locale)
        let outcome = await send(success: .sentNow) {
            try await self.notifier.sendTimeZonePreview(
                id: DiagnosticsPreview.timeZoneNotificationID,
                title: text.title,
                body: text.body
            )
        }
        timeZoneStatus = outcome.text
    }

    /// Reads the notification permission, which never prompts, and either sends or says why nothing was sent.
    private func send(
        success: PreviewSendOutcome,
        _ deliver: () async throws -> Void
    ) async -> PreviewSendOutcome {
        switch await notifier.authorization() {
        case .authorized:
            do {
                try await deliver()
                return success
            } catch {
                return .failed(error.localizedDescription)
            }
        case .denied:
            return .notificationsOff
        case .notDetermined:
            return .notificationsNotAllowedYet
        }
    }

    // MARK: The full-screen prompt and the sample banners

    /// The words of the prompt preview: sample alarm, rang at 7:00, follow-up at 7:06.
    func promptText() -> WakeUpPromptText {
        DiagnosticsPreview.samplePrompt(now: now(), calendar: calendar(), locale: locale)
    }

    /// The preview's "I'm up" button. It records what was pressed and nothing else.
    func promptImUpPressed() {
        promptResult = PreviewResult.promptImUp.line
    }

    /// The preview's "Not yet" button. It records what was pressed and nothing else.
    func promptNotYetPressed() {
        promptResult = PreviewResult.promptNotYet.line
    }

    /// The sample notice behind the sample Home banner. It is built fresh and never stored.
    func sampleTimeZoneNotice() -> TimeZoneChangeNotice {
        DiagnosticsPreview.sampleTimeZoneNotice(now: now(), calendar: calendar())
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

    // MARK: Background refresh

    /// The Background refresh block, read now: the system's setting through the status reader, and the times
    /// the refresh log holds. It reads and never writes.
    func backgroundRefreshReport() -> BackgroundRefreshReport {
        let latest = refreshLog.latest()
        return BackgroundRefreshReport.make(
            availability: backgroundRefreshStatus(),
            lastRequest: refreshLog.lastRequest(),
            lastBackgroundRefresh: refreshLog.lastRun(of: .backgroundRefresh),
            lastTimeZoneEvent: refreshLog.lastRun(of: .timeZoneChange),
            lastResync: latest.map { ResyncStamp(words: $0.reason.plainWords, time: $0.at) },
            calendar: calendar(),
            locale: locale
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

extension BackgroundRefreshAvailability {
    /// Maps the system's answer. An answer a later iOS adds reads as not known.
    init(_ status: UIBackgroundRefreshStatus) {
        switch status {
        case .available: self = .available
        case .denied: self = .denied
        case .restricted: self = .restricted
        @unknown default: self = .unknown
        }
    }
}

import BirdiCore
import Foundation
import UserNotifications

// The seam between the Previews and tests screen and UserNotifications (CHK-02, SCHED-03). The lab only talks
// to a `PreviewNotifier`, so its whole flow runs in CI against `FakePreviewNotifier`.

/// One test "Are you up?" notification: the real title style and category, a body that says it is a test, and
/// a payload that carries the fixed preview alarm ID (`DiagnosticsPreview.alarmID`).
struct WakeUpCheckPreview: Sendable, Equatable {
    let id: String
    let title: String
    let body: String
    let payload: WakeUpCheckPayload
    /// Seconds until the system shows it.
    let delay: TimeInterval
}

/// Sends the two preview notifications. There is deliberately no method that asks for permission: a preview
/// can only read the answer the person already gave, so the single permission request stays in the Wake-Up
/// Check toggle (D-08, T-01-52).
@MainActor
protocol PreviewNotifier: AnyObject {
    /// What the system says now. Never prompts.
    func authorization() async -> NotificationAuthorization
    /// Schedules the test "Are you up?" notification, with both buttons.
    func sendWakeUpCheckPreview(_ preview: WakeUpCheckPreview) async throws
    /// Shows a test "Time zone changed" notification at once under `id`.
    func sendTimeZonePreview(id: String, title: String, body: String) async throws
}

/// The real notifier, on `UNUserNotificationCenter`.
@MainActor
final class UserNotificationsPreviewNotifier: PreviewNotifier {
    func authorization() async -> NotificationAuthorization {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .authorized, .provisional, .ephemeral: return .authorized
        case .denied: return .denied
        @unknown default: return .denied
        }
    }

    func sendWakeUpCheckPreview(_ preview: WakeUpCheckPreview) async throws {
        let content = UNMutableNotificationContent()
        content.title = preview.title
        content.body = preview.body
        // The real category, so both buttons show, and the real payload shape, so it parses like a real one.
        content.categoryIdentifier = UserNotificationsCheckNotifier.categoryIdentifier
        content.userInfo = CheckNotification(
            alarmID: preview.payload.alarmID,
            originalFireDate: preview.payload.originalFireDate,
            notifyAt: preview.payload.originalFireDate
        ).userInfo
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, preview.delay), repeats: false)
        let request = UNNotificationRequest(identifier: preview.id, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func sendTimeZonePreview(id: String, title: String, body: String) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = UserNotificationsTimeZoneNotifier.threadIdentifier
        // A nil trigger shows the notification at once.
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        try await UNUserNotificationCenter.current().add(request)
    }
}

/// In-memory notifier used by tests. It records every send, can say notifications are off or not allowed yet,
/// and can fail.
@MainActor
final class FakePreviewNotifier: PreviewNotifier {
    struct TimeZoneSend: Equatable, Sendable {
        let id: String
        let title: String
        let body: String
    }

    var state: NotificationAuthorization
    /// Set to make every send throw this error.
    var failure: (any Error)?
    private(set) var wakeUpCheckSends: [WakeUpCheckPreview] = []
    private(set) var timeZoneSends: [TimeZoneSend] = []
    private(set) var authorizationReads = 0

    init(authorization: NotificationAuthorization = .authorized) {
        self.state = authorization
    }

    func authorization() async -> NotificationAuthorization {
        authorizationReads += 1
        return state
    }

    func sendWakeUpCheckPreview(_ preview: WakeUpCheckPreview) async throws {
        if let failure { throw failure }
        wakeUpCheckSends.append(preview)
    }

    func sendTimeZonePreview(id: String, title: String, body: String) async throws {
        if let failure { throw failure }
        timeZoneSends.append(TimeZoneSend(id: id, title: title, body: body))
    }
}

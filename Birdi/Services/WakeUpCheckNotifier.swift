import BirdiCore
import Foundation
import UserNotifications

// The seam between the Wake-Up Check coordinator and UserNotifications (CHK-01, CHK-02). The coordinator only
// talks to a `WakeUpCheckNotifier`, so its whole flow runs in CI against `FakeWakeUpCheckNotifier`.

/// Where the system stands on letting Birdi show notifications.
enum NotificationAuthorization: Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

/// What a Wake-Up Check notification carries in its `userInfo`, and the only thing the app reads back from
/// one (threat T-01-26). The payload never holds an AlarmKit ID: the alarm to cancel is looked up in the
/// local store from these two values.
struct WakeUpCheckPayload: Sendable, Equatable {
    static let alarmIDKey = "alarmID"
    static let originalFireDateKey = "originalFireDate"

    let alarmID: UUID
    /// The primary alarm's fire date, which keys the check.
    let originalFireDate: Date

    init(alarmID: UUID, originalFireDate: Date) {
        self.alarmID = alarmID
        self.originalFireDate = originalFireDate
    }

    /// Reads a payload from a notification's `userInfo`. Anything missing, mistyped or out of range gives
    /// nil, so a malformed or forged payload is ignored instead of acted on.
    init?(userInfo: [AnyHashable: Any]) {
        guard
            let idText = userInfo[Self.alarmIDKey] as? String,
            let alarmID = UUID(uuidString: idText)
        else { return nil }

        let epoch: Double
        if let value = userInfo[Self.originalFireDateKey] as? Double {
            epoch = value
        } else if let value = userInfo[Self.originalFireDateKey] as? Int {
            epoch = Double(value)
        } else {
            return nil
        }
        guard epoch.isFinite, epoch > 0 else { return nil }

        self.alarmID = alarmID
        self.originalFireDate = Date(timeIntervalSince1970: epoch)
    }
}

/// One "Are you up?" notification Birdi wants pending (CHK-02): shown at the original time plus the delay.
struct CheckNotification: Sendable, Equatable {
    static let idPrefix = "wakeupcheck."

    let id: String
    let alarmID: UUID
    let originalFireDate: Date
    let notifyAt: Date

    init(alarmID: UUID, originalFireDate: Date, notifyAt: Date) {
        self.id = Self.id(alarmID: alarmID, originalFireDate: originalFireDate)
        self.alarmID = alarmID
        self.originalFireDate = originalFireDate
        self.notifyAt = notifyAt
    }

    /// `wakeupcheck.<alarm id>.<epoch seconds of the original fire date>`.
    static func id(alarmID: UUID, originalFireDate: Date) -> String {
        let seconds = Int(originalFireDate.timeIntervalSince1970.rounded(.down))
        return "\(idPrefix)\(alarmID.uuidString).\(seconds)"
    }

    /// The notification's `userInfo`: property-list values only.
    var userInfo: [AnyHashable: Any] {
        let info: [AnyHashable: Any] = [
            WakeUpCheckPayload.alarmIDKey: alarmID.uuidString,
            WakeUpCheckPayload.originalFireDateKey: originalFireDate.timeIntervalSince1970,
        ]
        return info
    }
}

@MainActor
protocol WakeUpCheckNotifier: AnyObject {
    func authorization() async -> NotificationAuthorization
    /// Asks the system for permission. The answer is the new state, whatever the user chose.
    func requestAuthorization() async -> NotificationAuthorization
    /// The IDs of Wake-Up Check notifications that are scheduled and have not been shown yet.
    func pendingCheckIDs() async -> Set<String>
    func add(_ check: CheckNotification) async throws
    func remove(ids: Set<String>)
}

/// The real notifier, on `UNUserNotificationCenter`.
@MainActor
final class UserNotificationsCheckNotifier: WakeUpCheckNotifier {
    // `nonisolated`: the notification delegate reads these off the main actor.
    nonisolated static let categoryIdentifier = "WAKE_UP_CHECK"
    nonisolated static let imUpActionIdentifier = "IM_UP"
    nonisolated static let notYetActionIdentifier = "NOT_YET"

    /// The category that gives the notification its two answers, "I'm up" then "Not yet", the same two the
    /// full-screen prompt offers (CHK-02). Neither action carries `.foreground`, `.destructive` or
    /// `.authenticationRequired`, so tapping one does not open the app, does not look dangerous and works on
    /// a locked phone (RESEARCH A9; the AlarmKit device session confirms it for "I'm up"). iOS shows the list
    /// only when the person presses and holds the notification or pulls it down; a plain tap is the body tap.
    static var category: UNNotificationCategory {
        let imUp = UNNotificationAction(
            identifier: imUpActionIdentifier, title: WakeUpPromptText.confirmTitle, options: []
        )
        let notYet = UNNotificationAction(
            identifier: notYetActionIdentifier, title: WakeUpPromptText.declineTitle, options: []
        )
        return UNNotificationCategory(
            identifier: categoryIdentifier,
            actions: [imUp, notYet],
            intentIdentifiers: [],
            options: []
        )
    }

    // A fresh `UNUserNotificationCenter.current()` per call, so no center is held across an await.

    func authorization() async -> NotificationAuthorization {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return Self.map(settings.authorizationStatus)
    }

    func requestAuthorization() async -> NotificationAuthorization {
        // A refusal is not an error here: the state read back below says what the user chose.
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        return await authorization()
    }

    func pendingCheckIDs() async -> Set<String> {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return Set(requests.map(\.identifier).filter { $0.hasPrefix(CheckNotification.idPrefix) })
    }

    func add(_ check: CheckNotification) async throws {
        let content = UNMutableNotificationContent()
        content.title = "Are you up?"
        content.body = "Tap I'm up so your Wake-Up Check alarm stays quiet."
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = check.userInfo
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, check.notifyAt.timeIntervalSinceNow),
            repeats: false
        )
        let request = UNNotificationRequest(identifier: check.id, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func remove(ids: Set<String>) {
        guard !ids.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Array(ids))
        // A check that was already shown and answered should not linger in Notification Center.
        center.removeDeliveredNotifications(withIdentifiers: Array(ids))
    }

    private static func map(_ status: UNAuthorizationStatus) -> NotificationAuthorization {
        switch status {
        case .notDetermined: .notDetermined
        case .authorized, .provisional, .ephemeral: .authorized
        case .denied: .denied
        @unknown default: .denied
        }
    }
}

/// In-memory notifier used by tests and previews. It keeps its notifications in a dictionary, can answer a
/// permission request with a chosen value, and can be told to refuse every `add`.
@MainActor
final class FakeWakeUpCheckNotifier: WakeUpCheckNotifier {
    var state: NotificationAuthorization
    /// What `requestAuthorization()` turns the state into while it is `.notDetermined`.
    var answerOnRequest: NotificationAuthorization = .authorized
    /// Set to make every `add` throw this error.
    var addFailure: (any Error)?
    private(set) var notifications: [String: CheckNotification] = [:]
    private(set) var addCount = 0
    private(set) var requestCount = 0
    /// Every `remove(ids:)` call, in order.
    private(set) var removeCalls: [Set<String>] = []

    init(authorization: NotificationAuthorization = .authorized) {
        self.state = authorization
    }

    func authorization() async -> NotificationAuthorization {
        state
    }

    func requestAuthorization() async -> NotificationAuthorization {
        requestCount += 1
        await Task.yield()
        if state == .notDetermined {
            state = answerOnRequest
        }
        return state
    }

    func pendingCheckIDs() async -> Set<String> {
        Set(notifications.keys)
    }

    func add(_ check: CheckNotification) async throws {
        addCount += 1
        await Task.yield()
        if let addFailure { throw addFailure }
        notifications[check.id] = check
    }

    func remove(ids: Set<String>) {
        removeCalls.append(ids)
        for id in ids { notifications[id] = nil }
    }

    /// Test control: the notification was shown, so it is no longer pending.
    func markDelivered(_ id: String) {
        notifications[id] = nil
    }
}

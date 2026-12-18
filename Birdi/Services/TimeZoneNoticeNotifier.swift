import Foundation
import UserNotifications

// The seam between the time zone coordinator and UserNotifications (SCHED-03). The coordinator only talks to
// a `TimeZoneNoticeNotifier`, so its whole flow runs in CI against `FakeTimeZoneNoticeNotifier`.

/// Posts the one "Time zone changed" notification. It never asks for permission: the single permission
/// request stays in the Wake-Up Check toggle (D-08), and the Home banner shows whatever the permission is.
@MainActor
protocol TimeZoneNoticeNotifier: AnyObject {
    /// True when the user has already allowed notifications. Never prompts.
    func isAuthorized() async -> Bool
    /// Shows the notification at once under `id`.
    func post(id: String, title: String, body: String) async throws
}

/// The real notifier, on `UNUserNotificationCenter`.
@MainActor
final class UserNotificationsTimeZoneNotifier: TimeZoneNoticeNotifier {
    static let threadIdentifier = "birdi.timezone"

    func isAuthorized() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .notDetermined, .denied: return false
        @unknown default: return false
        }
    }

    func post(id: String, title: String, body: String) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = Self.threadIdentifier
        // A nil trigger shows the notification at once.
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        try await UNUserNotificationCenter.current().add(request)
    }
}

/// In-memory notifier used by tests and previews. It records every post, can say notifications are not
/// allowed, can fail, and can hold a post open until a test releases it.
@MainActor
final class FakeTimeZoneNoticeNotifier: TimeZoneNoticeNotifier {
    struct Post: Equatable, Sendable {
        let id: String
        let title: String
        let body: String
    }

    var authorized: Bool
    /// Set to make every `post` throw this error.
    var failure: (any Error)?
    /// While true, `post` waits until `releasePosts()`.
    var holdPosts = false
    /// The posts that completed, in order.
    private(set) var posts: [Post] = []
    /// How many times `post` was entered, including posts that are still held.
    private(set) var postAttempts = 0
    private var held: [CheckedContinuation<Void, Never>] = []

    init(authorized: Bool = true) {
        self.authorized = authorized
    }

    func isAuthorized() async -> Bool {
        authorized
    }

    func post(id: String, title: String, body: String) async throws {
        postAttempts += 1
        if holdPosts {
            await withCheckedContinuation { held.append($0) }
        }
        if let failure { throw failure }
        posts.append(Post(id: id, title: title, body: body))
    }

    /// Lets every held post finish and stops holding new ones.
    func releasePosts() {
        holdPosts = false
        let waiting = held
        held = []
        for continuation in waiting { continuation.resume() }
    }
}

import Foundation
import UIKit
import UserNotifications

/// Owns the app's services for the life of the process and answers the Wake-Up Check notification.
///
/// The notification delegate and the WAKE_UP_CHECK category are registered in
/// `application(_:didFinishLaunchingWithOptions:)`, which runs before the first scene. An "I'm up" tapped
/// while Birdi is closed launches the app in the background and the system hands the response to the
/// delegate that is set at that moment, so a delegate set later (for instance in a view's `.task`) would
/// lose it (RESEARCH Pitfall 8, CHK-02).
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// One services graph per process. `BirdiApp` reads it from here.
    let services: AppServices
    let lifecycle: AppLifecycle
    private let isTestHost: Bool

    var wakeUpChecks: WakeUpCheckCoordinator { services.wakeUpChecks }

    override init() {
        // A hosted XCTest run gets fake services, so it never schedules a real alarm or notification.
        let isTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let services = isTestHost ? AppServices.forTestHost() : AppServices.live()
        self.isTestHost = isTestHost
        self.services = services
        self.lifecycle = AppLifecycle(services: services)
        super.init()
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        if !isTestHost {
            let center = UNUserNotificationCenter.current()
            center.delegate = self
            center.setNotificationCategories([UserNotificationsCheckNotifier.category])
        }
        return true
    }

    // MARK: UNUserNotificationCenterDelegate
    //
    // The async forms, and `nonisolated`: the system may call them off the main actor. Each one reads what it
    // needs from the response into plain values first, then hops to the main actor for the work.

    /// A check that arrives while Birdi is open still shows, so the user can answer it.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    /// "I'm up", or a tap on the notification itself, confirms the check (CHK-02).
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let action = response.actionIdentifier
        guard
            action == UserNotificationsCheckNotifier.imUpActionIdentifier
                || action == UNNotificationDefaultActionIdentifier
        else { return }
        // A payload that does not parse is ignored (threat T-01-26).
        guard let payload = WakeUpCheckPayload(userInfo: response.notification.request.content.userInfo) else {
            return
        }
        await confirm(payload)
    }

    private func confirm(_ payload: WakeUpCheckPayload) async {
        await wakeUpChecks.confirm(payload)
    }
}

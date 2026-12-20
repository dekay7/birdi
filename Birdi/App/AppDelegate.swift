import BirdiCore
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
    var wakeUpPrompts: WakeUpPromptCoordinator { services.wakeUpPrompts }

    override init() {
        // A hosted XCTest run gets fake services, so it never schedules a real alarm or notification.
        let isTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let services = isTestHost ? AppServices.forTestHost() : AppServices.live()
        self.isTestHost = isTestHost
        self.services = services
        self.lifecycle = AppLifecycle(services: services)
        super.init()
    }

    /// For tests: the delegate over services the test built. It does not register the notification center.
    init(services: AppServices) {
        self.isTestHost = true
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
    // The completion-handler forms, and `nonisolated` because the system calls them on its own queue. They
    // must not be the async forms: for an async delegate method the compiler makes the Objective-C entry
    // itself, awaits the body and then calls the system's completion handler on whatever thread the
    // continuation resumed on. A nonisolated body resumes on the cooperative pool, UIKit's
    // `_updateSnapshotAndStateRestorationWithAction:windowScene:` then ran off the main thread, and its
    // main-thread assertion aborted the app when "Are you up?" was tapped (build 3, T-01-34). Each method
    // reads plain values from the system objects on the calling thread, then a main-actor Task does the work
    // and calls the completion handler, once, on every path. `scripts/check_guards.sh` rejects the async form.

    /// A check that arrives while Birdi is open still shows, so the user can answer it.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions) -> Void
    ) {
        presentationOptions(completion: completionHandler)
    }

    /// "I'm up" confirms the check. "Not yet" only dismisses it. A tap on the notification itself opens Birdi and
    /// shows the "Are you up?" prompt (CHK-02). A response to a preview notification only reaches the preview
    /// screen.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        // Only plain values leave this method, so the non-Sendable response never crosses an isolation boundary.
        let input = NotificationResponseInput(
            actionIdentifier: response.actionIdentifier,
            userInfo: response.notification.request.content.userInfo
        )
        deliver(input, completion: completionHandler)
    }

    // MARK: Seams the delegate methods call (tested without system objects)

    /// Handles the response on the main actor, then calls UIKit's completion handler there, once.
    nonisolated func deliver(_ input: NotificationResponseInput, completion: @escaping @Sendable () -> Void) {
        Task { @MainActor in
            await self.handle(input)
            completion()
        }
    }

    /// Answers `willPresent` on the main actor: banner, sound and Notification Center. Without `.list` iOS shows a
    /// foreground notification as a banner only and never keeps it in Notification Center.
    nonisolated func presentationOptions(
        completion: @escaping @Sendable (UNNotificationPresentationOptions) -> Void
    ) {
        Task { @MainActor in
            completion([.banner, .list, .sound])
        }
    }

    /// A response that carries the preview's sentinel alarm ID goes to the preview screen's lab and nothing
    /// else, before any real branch (T-01-49). After that line the code is the real path. The "I'm up" action
    /// with a payload still confirms the check directly, a shortcut for a person who knows what they are
    /// answering. "Not yet" does nothing at all: the follow-up alarm is left to ring, nothing is written and no
    /// prompt is forced open (T-01-51). The default tap does not confirm: it opens Birdi, and the prompt
    /// appears because the rule says a check is active, so the person must press "I'm up" there.
    /// `notificationTapped` re-runs that rule for the case where Birdi is already in the foreground and no
    /// scene change will. A payload that does not parse, and any other action, is ignored (threat T-01-26).
    /// The AlarmKit ID is never taken from the payload. The completion path is `deliver`'s and is not changed
    /// here.
    @MainActor
    func handle(_ input: NotificationResponseInput) async {
        guard let payload = input.payload else { return }
        if input.isPreview {
            services.previewLab.recordResponse(actionIdentifier: input.actionIdentifier)
            return
        }
        if input.actionIdentifier == UserNotificationsCheckNotifier.imUpActionIdentifier {
            await wakeUpChecks.confirm(payload)
        } else if input.actionIdentifier == UserNotificationsCheckNotifier.notYetActionIdentifier {
            // Deliberately nothing: "Not yet" is not a snooze and not an answer. It only dismisses the
            // notification, so the follow-up alarm still rings and the prompt is not forced open.
        } else if input.actionIdentifier == UNNotificationDefaultActionIdentifier {
            wakeUpPrompts.notificationTapped(payload)
        }
    }
}

/// What the delegate reads from a notification response: plain values only, so it can cross to the main
/// actor. The payload is nil when `userInfo` does not hold a valid Wake-Up Check payload.
struct NotificationResponseInput: Sendable, Equatable {
    let actionIdentifier: String
    let payload: WakeUpCheckPayload?

    init(actionIdentifier: String, payload: WakeUpCheckPayload?) {
        self.actionIdentifier = actionIdentifier
        self.payload = payload
    }

    /// True when the payload carries the fixed preview alarm ID, so the response belongs to a test
    /// notification sent from Previews and tests and must never reach a real branch.
    var isPreview: Bool {
        payload?.alarmID == DiagnosticsPreview.alarmID
    }

    init(actionIdentifier: String, userInfo: [AnyHashable: Any]) {
        self.init(actionIdentifier: actionIdentifier, payload: WakeUpCheckPayload(userInfo: userInfo))
    }
}

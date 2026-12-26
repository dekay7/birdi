import BirdiCore
import SwiftUI
import UIKit

/// The window the Active Alarm is shown in, above everything else in Birdi (ACT-04, D-10, G-02-20).
///
/// A `fullScreenCover` on the app root cannot be presented while the alarm editor or Settings is open. A
/// window at a higher level is in front of every window below it, with their sheets, covers and alerts, so one
/// rule covers them all. Nothing underneath is closed or touched, so unsaved edits are still there afterwards.
///
/// The window is never made the key window. It exists only while an alarm is ringing or a challenge is
/// on screen: `hide()` lets go of it.
@MainActor
final class ActiveAlarmWindow {
    /// The `accessibilityIdentifier` of the window.
    static let identifier = "birdi.activeAlarmWindow"

    /// The window on screen, or nil.
    private(set) var window: UIWindow?
    private var host: UIHostingController<Content>?

    /// What the window hosts: the ringing screen or the challenge. Both live in one view, so going from one to the
    /// other is a crossfade in the same window.
    struct Content: View {
        enum Screen {
            /// The ringing screen. A Heavy Sleeper alarm has `challengeLine` and Start challenge instead of Slide to
            /// Wake.
            case ringing(
                ActiveAlarmInfo, onSlideToWake: () -> Void, onStartChallenge: () -> Void)
            case challenge(ChallengeCoordinator, ChallengeEnvironment)
        }

        let screen: Screen

        /// What the window shows, for its `accessibilityValue`.
        var name: String {
            switch screen {
            case .ringing(let info, _, _): info.challenge == nil ? "slideToWake" : "startChallenge"
            case .challenge: "challenge"
            }
        }

        var body: some View {
            ZStack {
                switch screen {
                case .ringing(let info, let onSlideToWake, let onStartChallenge):
                    // A second alarm gets a new identity, so its slider starts at the beginning.
                    ringing(info, onSlideToWake: onSlideToWake, onStartChallenge: onStartChallenge)
                        .id(info.alarmKitID)
                        .transition(.opacity)
                case .challenge(let coordinator, let environment):
                    ChallengeHost(coordinator: coordinator, environment: environment)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: name)
        }

        private func ringing(
            _ info: ActiveAlarmInfo, onSlideToWake: @escaping () -> Void,
            onStartChallenge: @escaping () -> Void
        ) -> ActiveAlarmView {
            guard let session = info.challenge else {
                return ActiveAlarmView(label: info.label, fireDate: info.fireDate, onSlideToWake: onSlideToWake)
            }
            return ActiveAlarmView(
                label: info.label,
                fireDate: info.fireDate,
                onSlideToWake: onSlideToWake,
                challengeLine: ChallengeText.ringingLine(
                    type: session.type, count: session.config.targetCount,
                    object: PhotoObjectCatalog.object(id: session.photoObjectID)),
                message: ChallengeHost.message(for: session),
                onStartChallenge: onStartChallenge)
        }
    }

    /// Puts `content` on screen, or updates the window that is already there. Without `animated` a new window is
    /// there at once. Without a window scene nothing happens; the caller tries again when the scene becomes active.
    func show(_ content: Content, animated: Bool = true) {
        if let host {
            host.rootView = content
            window?.accessibilityValue = content.name
            return
        }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return
        }
        // The keyboard would cover the slider. The editor's draft already has every typed character.
        for other in scene.windows {
            other.endEditing(true)
        }

        let host = UIHostingController(rootView: content)
        let window = UIWindow(windowScene: scene)
        window.accessibilityIdentifier = Self.identifier
        window.windowLevel = .alert + 1
        window.rootViewController = host
        window.accessibilityViewIsModal = true
        window.accessibilityValue = content.name
        if animated {
            window.alpha = 0
            window.isHidden = false
            UIView.animate(withDuration: 0.3) { window.alpha = 1 }
        } else {
            window.isHidden = false
        }
        UIAccessibility.post(notification: .screenChanged, argument: host.view)
        self.host = host
        self.window = window
    }

    /// Takes the window down. It is dropped and stops taking touches at once, so nothing can be blocked by it,
    /// then fades out and is hidden.
    func hide() {
        guard let window else { return }
        self.window = nil
        host = nil
        window.isUserInteractionEnabled = false
        window.accessibilityViewIsModal = false
        UIView.animate(withDuration: 0.3) {
            window.alpha = 0
        } completion: { _ in
            window.isHidden = true
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }
}

/// Keeps one `ActiveAlarmWindow` in line with the coordinator's route: shown for an Active Alarm or a
/// challenge, hidden for anything else.
private struct ActiveAlarmPresenter: ViewModifier {
    let coordinator: BedsideCoordinator

    @State private var alarmWindow = ActiveAlarmWindow()
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onAppear { sync() }
            .onChange(of: coordinator.route) { sync() }
            .onChange(of: scenePhase) { _, phase in
                // A ring noticed while there was no window scene to use is shown now.
                if phase == .active {
                    sync()
                }
            }
    }

    private func sync() {
        let coordinator = coordinator
        switch coordinator.route {
        case .activeAlarm(let info)?:
            alarmWindow.show(
                .init(
                    screen: .ringing(
                        info,
                        onSlideToWake: { Task { await coordinator.slideToWake() } },
                        onStartChallenge: { Task { await coordinator.startChallenge() } })))
        case .challenge?:
            guard let parts = coordinator.challengeParts else { return }
            alarmWindow.show(
                .init(screen: .challenge(parts.coordinator, parts.environment)),
                animated: !parts.coordinator.opensWithoutFade)
        case .bedside?, nil:
            alarmWindow.hide()
        }
    }
}

extension View {
    /// Shows the Active Alarm above everything in Birdi while `coordinator` has one.
    func activeAlarmWindow(_ coordinator: BedsideCoordinator) -> some View {
        modifier(ActiveAlarmPresenter(coordinator: coordinator))
    }
}

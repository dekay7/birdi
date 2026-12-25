import SwiftUI
import UIKit

/// The window the Active Alarm is shown in.
@MainActor
final class ActiveAlarmWindow {
    /// The `accessibilityIdentifier` of the window.
    static let identifier = "birdi.activeAlarmWindow"

    private(set) var window: UIWindow?

    func show(_ info: ActiveAlarmInfo, onSlideToWake: @escaping () -> Void) {}

    func hide() {}
}

extension View {
    /// Shows the Active Alarm while `coordinator` has one.
    func activeAlarmWindow(_ coordinator: BedsideCoordinator) -> some View {
        self
    }
}

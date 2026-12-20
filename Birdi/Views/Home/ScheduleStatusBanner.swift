import BirdiCore
import SwiftUI
import UIKit

/// Says why alarms might not ring, so a scheduling problem is never silent (SCHED-07). One message at a
/// time, most serious first. The order and every word live in BirdiCore (`scheduleStatus`), where Linux
/// tests pin them:
///
/// 1. Alarm scheduling is paused because Birdi could not trust what it read: the saved alarms did not open
///    or could not be read, or iOS would not list its alarms. Nothing was changed and scheduled alarms ring.
/// 2. Alarm permission is off in iOS Settings, with a button that opens Settings.
/// 3. Ring Alarms on This Device is off.
/// 4. AlarmKit's limit stopped Birdi from scheduling everything.
/// 5. Another scheduling error happened.
///
/// Nothing shows when everything is fine, and a message goes away on its own once its cause does, because
/// the scheduler republishes the state this reads.
struct ScheduleStatusBanner: View {
    @Environment(AppServices.self) private var services
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let status = Self.status(services: services) {
            ScheduleStatusBannerContent(status: status, onOpenSettings: { openSettings() })
        }
    }

    /// Maps the scheduler's state into the BirdiCore rule. Internal so CI can test the mapping.
    static func status(services: AppServices) -> ScheduleStatus? {
        var limitReached = false
        var schedulingError = false
        switch services.scheduler.lastIssue {
        case .limitReached: limitReached = true
        case .engine: schedulingError = true
        case nil: break
        }
        return scheduleStatus(
            pause: services.scheduler.pause,
            alarmPermissionDenied: services.scheduler.authorization == .denied,
            ringAlarmsOnThisDevice: services.settings.ringAlarmsOnThisDevice,
            limitReached: limitReached,
            schedulingError: schedulingError
        )
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }
}

/// The banner's layout for one status. Alarms Home shows it with a real Open Settings closure, and Settings,
/// Diagnostics, Previews and tests shows the same view for each sample status with no closure, so the preview
/// has no Open Settings button. The button shows only for `.denied`, and only when the closure exists.
struct ScheduleStatusBannerContent: View {
    let status: ScheduleStatus
    let onOpenSettings: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(status.message)
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if status == .denied, let onOpenSettings {
                    Button("Open Settings") { onOpenSettings() }
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding()
        .background(.thinMaterial)
        .accessibilityElement(children: .contain)
    }
}

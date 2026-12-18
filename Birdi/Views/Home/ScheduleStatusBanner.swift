import SwiftUI
import UIKit

/// Says why alarms might not ring, so a scheduling problem is never silent (SCHED-07). One message at a
/// time, most serious first:
///
/// 1. Alarm permission is off in iOS Settings, with a button that opens Settings.
/// 2. Ring Alarms on This Device is off.
/// 3. AlarmKit's limit stopped Birdi from scheduling everything, or another scheduling error happened.
/// 4. Birdi could not open its saved alarms.
///
/// Nothing shows when everything is fine, and the denied message goes away on its own once permission
/// returns, because the scheduler republishes its authorization state.
struct ScheduleStatusBanner: View {
    @Environment(AppServices.self) private var services
    @Environment(\.openURL) private var openURL

    private enum Message {
        case denied
        case ringOff
        case limit
        case schedulingError
        case storage
    }

    var body: some View {
        if let message {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Text(text(for: message))
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if message == .denied {
                        Button("Open Settings") { openSettings() }
                            .buttonStyle(.bordered)
                    }
                }
            }
            .padding()
            .background(.thinMaterial)
            .accessibilityElement(children: .contain)
        }
    }

    private var message: Message? {
        if services.scheduler.authorization == .denied { return .denied }
        if !services.settings.ringAlarmsOnThisDevice { return .ringOff }
        switch services.scheduler.lastIssue {
        case .limitReached: return .limit
        case .engine: return .schedulingError
        case nil: break
        }
        if services.storageProblem != nil { return .storage }
        return nil
    }

    private func text(for message: Message) -> String {
        switch message {
        case .denied:
            "Alarms are off for Birdi. Your alarms cannot ring until you turn them on in iOS Settings."
        case .ringOff:
            "Alarms will not ring on this device. Turn on Ring Alarms on This Device in Settings."
        case .limit:
            "Birdi scheduled your nearest alarms. More are added as days pass."
        case .schedulingError:
            "Birdi could not schedule some alarms. It will try again the next time you open the app."
        case .storage:
            "Birdi could not open your saved alarms. Alarms you add now will be lost when you close the app."
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            openURL(url)
        }
    }
}

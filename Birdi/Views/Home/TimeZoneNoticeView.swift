import BirdiCore
import SwiftUI

/// Tells the user that a time zone change moved alarms to another day (SCHED-03). It sits at the top of
/// Alarms Home beside the schedule banner and the Wake-Up Check notices, names each alarm with its old and
/// new next ring, and stays until the user taps Dismiss or every listed ring has passed. It survives a
/// relaunch because the coordinator stores the notice. Nothing shows without one.
///
/// The banner is the same whatever the notification permission is: the local notification is posted only
/// when permission is already granted, and this view never depends on it.
struct TimeZoneNoticeView: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        // Read here, outside the timeline, so the view redraws when a notice appears or is dismissed.
        if let coordinator = services.timeZoneChanges, coordinator.notice != nil {
            // A 30 second tick so the banner goes away on its own once the last listed ring has passed.
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                if let notice = coordinator.visibleNotice() {
                    banner(notice, coordinator: coordinator)
                }
            }
        }
    }

    private func banner(_ notice: TimeZoneChangeNotice, coordinator: TimeZoneChangeCoordinator) -> some View {
        let locale = Locale.autoupdatingCurrent
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "globe")
                .foregroundStyle(.blue)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(notice.headline(locale: locale))
                    .font(.subheadline.weight(.semibold))
                ForEach(Array(notice.lines(locale: locale).enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.subheadline)
                }
                Button("Dismiss") {
                    coordinator.dismiss()
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .background(.thinMaterial)
        .accessibilityElement(children: .contain)
    }
}

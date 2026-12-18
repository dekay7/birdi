import BirdiShared
import SwiftData
import SwiftUI

/// In-app messages for Wake-Up Checks that could not run because notifications are off (CHK-01). They sit at
/// the top of Alarms Home, one per missed check from the last day, and each has a Dismiss button. Nothing
/// shows when notifications are allowed or nothing was missed.
struct WakeUpCheckNoticesView: View {
    @Environment(AppServices.self) private var services
    // Queried only so the list redraws when the wake history or the alarms change.
    @Query private var records: [WakeRecord]
    @Query private var alarms: [WakeAlarm]

    var body: some View {
        let coordinator = services.wakeUpChecks!
        let notices = coordinator.pendingNotices(records: records, alarms: alarms)
        if !notices.isEmpty {
            VStack(spacing: 0) {
                ForEach(notices) { notice in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "bell.slash.fill")
                            .foregroundStyle(.orange)
                            .accessibilityHidden(true)
                        Text(notice.text)
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button("Dismiss") {
                            coordinator.dismissNotice(notice)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding()
                    .background(.thinMaterial)
                    .accessibilityElement(children: .contain)
                }
            }
        }
    }
}

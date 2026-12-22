import BirdiCore
import SwiftUI

/// Says why Bedside Mode ended on its own: the battery ran low, or the alarm it waited for changed (BED-03).
/// It sits at the top of Alarms Home beside the schedule banner and the time zone notice, in the same layout,
/// and stays until the person dismisses it or starts Bedside Mode again. Nothing shows without a notice.
struct BedsideNoticeView: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        if let notice = services.bedside.notice {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: icon(for: notice))
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Text(BedsideEntryText.message(for: notice))
                        .font(.subheadline)
                    Button(BedsideEntryText.dismissNoticeTitle) {
                        services.bedside.dismissNotice()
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

    private func icon(for notice: BedsideNotice) -> String {
        switch notice {
        case .pausedForBattery: "battery.25percent"
        case .alarmChanged: "exclamationmark.triangle.fill"
        }
    }
}

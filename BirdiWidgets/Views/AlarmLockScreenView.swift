import ActivityKit
import AlarmKit
import BirdiShared
import SwiftUI
import WidgetKit

/// Lock Screen presentation of a ringing alarm. It reads only `context.attributes.metadata`
/// (DATA-06): no App Group and no shared container.
struct AlarmLockScreenView: View {
    let context: ActivityViewContext<AlarmAttributes<BirdiAlarmMetadata>>

    var body: some View {
        let metadata = context.attributes.metadata ?? BirdiAlarmMetadata()
        let lines = AlarmDisplay.lines(
            label: metadata.label,
            sunriseTime: metadata.sunriseTime,
            hasChallenge: metadata.hasChallenge,
            calendar: .current,
            locale: .current
        )
        HStack(spacing: 12) {
            Image(systemName: "alarm.fill")
                .font(.title2)
                .foregroundStyle(context.attributes.tintColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(lines[0])
                    .font(.title2.bold())
                    .lineLimit(1)
                    .truncationMode(.tail)
                ForEach(Array(lines.dropFirst().enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
    }
}

import ActivityKit
import AlarmKit
import BirdiShared
import SwiftUI
import WidgetKit

/// Lock Screen and StandBy presentation of a ringing alarm. It reads only `context.attributes.metadata`
/// (DATA-06): no App Group and no shared container.
struct AlarmLockScreenView: View {
    let context: ActivityViewContext<AlarmAttributes<BirdiAlarmMetadata>>

    /// True when the system shows the activity full screen, as StandBy does.
    @Environment(\.isActivityFullscreen) private var isFullscreen

    var body: some View {
        let metadata = context.attributes.metadata ?? BirdiAlarmMetadata()
        let lines = AlarmDisplay.lines(
            label: metadata.label,
            sunriseTime: metadata.sunriseTime,
            hasChallenge: metadata.hasChallenge,
            calendar: .current,
            locale: .current
        )
        Group {
            if isFullscreen {
                standBy(lines)
            } else {
                lockScreen(lines)
            }
        }
        .padding()
    }

    private func lockScreen(_ lines: [String]) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "alarm.fill")
                .font(.title2)
                .foregroundStyle(context.attributes.tintColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(lines[0])
                    .font(.title2.bold())
                    .lineLimit(1)
                    .truncationMode(.tail)
                detailLines(lines, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
    }

    /// Large and centered so it reads from across the room.
    private func standBy(_ lines: [String]) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "alarm.fill")
                .font(.system(size: 44))
                .foregroundStyle(context.attributes.tintColor)
            Text(lines[0])
                .font(.largeTitle.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .truncationMode(.tail)
            detailLines(lines, alignment: .center)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func detailLines(_ lines: [String], alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            ForEach(Array(lines.dropFirst().enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }
}

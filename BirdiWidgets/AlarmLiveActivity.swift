import ActivityKit
import AlarmKit
import BirdiShared
import SwiftUI
import WidgetKit

/// Lock Screen and Dynamic Island presentation for a ringing alarm. Plan 01-10 builds the full design.
struct AlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<BirdiAlarmMetadata>.self) { context in
            HStack(spacing: 12) {
                Image(systemName: "alarm")
                Text(Self.title(for: context.attributes.metadata))
                    .font(.headline)
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "alarm")
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(Self.title(for: context.attributes.metadata))
                }
            } compactLeading: {
                Image(systemName: "alarm")
            } compactTrailing: {
                Image(systemName: "alarm")
            } minimal: {
                Image(systemName: "alarm")
            }
        }
    }

    private static func title(for metadata: BirdiAlarmMetadata?) -> String {
        guard let label = metadata?.label, !label.isEmpty else { return "Alarm" }
        return label
    }
}

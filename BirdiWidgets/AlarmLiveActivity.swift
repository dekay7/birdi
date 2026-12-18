import ActivityKit
import AlarmKit
import BirdiShared
import SwiftUI
import WidgetKit

/// Lock Screen, Dynamic Island and StandBy presentation for a ringing alarm (WGT-01). Every view is built
/// from `AlarmAttributes<BirdiAlarmMetadata>` alone; two alarms ringing together are two separate
/// activities, each rendering its own metadata.
struct AlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<BirdiAlarmMetadata>.self) { context in
            AlarmLockScreenView(context: context)
                .activityBackgroundTint(context.attributes.tintColor.opacity(0.18))
                .activitySystemActionForegroundColor(context.attributes.tintColor)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    AlarmIslandViews.expandedLeading(context)
                }
                DynamicIslandExpandedRegion(.center) {
                    AlarmIslandViews.expandedCenter(context)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    AlarmIslandViews.expandedBottom(context)
                }
            } compactLeading: {
                AlarmIslandViews.compactLeading(context)
            } compactTrailing: {
                AlarmIslandViews.compactTrailing(context)
            } minimal: {
                AlarmIslandViews.minimal(context)
            }
        }
    }
}

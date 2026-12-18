import ActivityKit
import AlarmKit
import BirdiShared
import SwiftUI
import WidgetKit

/// Dynamic Island regions for a ringing alarm. Every string comes from `AlarmDisplay` and every value
/// from the alarm's own metadata (DATA-06), so two alarms ringing together each show their own content.
enum AlarmIslandViews {
    typealias Context = ActivityViewContext<AlarmAttributes<BirdiAlarmMetadata>>

    /// Nil metadata renders the same as default metadata.
    private static func metadata(_ context: Context) -> BirdiAlarmMetadata {
        context.attributes.metadata ?? BirdiAlarmMetadata()
    }

    private static func lines(_ context: Context) -> [String] {
        let metadata = metadata(context)
        return AlarmDisplay.lines(
            label: metadata.label,
            sunriseTime: metadata.sunriseTime,
            hasChallenge: metadata.hasChallenge,
            calendar: .current,
            locale: .current
        )
    }

    private static func glyph(_ context: Context) -> some View {
        Image(systemName: "alarm.fill")
            .foregroundStyle(context.attributes.tintColor)
    }

    // MARK: Expanded

    static func expandedLeading(_ context: Context) -> some View {
        glyph(context)
    }

    static func expandedCenter(_ context: Context) -> some View {
        Text(AlarmDisplay.title(label: metadata(context).label))
            .font(.headline)
            .lineLimit(1)
            .truncationMode(.tail)
    }

    static func expandedBottom(_ context: Context) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(lines(context).dropFirst().enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }

    // MARK: Compact and minimal

    static func compactLeading(_ context: Context) -> some View {
        glyph(context)
    }

    /// The first 8 Characters of the title. Counting Characters keeps an emoji whole.
    static func compactTrailing(_ context: Context) -> some View {
        Text(AlarmDisplay.compactTitle(label: metadata(context).label))
            .lineLimit(1)
    }

    static func minimal(_ context: Context) -> some View {
        glyph(context)
    }
}

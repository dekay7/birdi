import BirdiCore
import Foundation

/// What the Next Alarm card shows (HOME-02), built from BirdiCore's `nextAlarmSummary` so the card holds no
/// scheduling rules of its own. A value type, so tests compare it directly.
///
/// The card acts on one occurrence only, the soonest real ring across all alarms (D-04): `upcomingAlarmID`
/// and `upcomingFireDate` name it, and Skip Next and I'm Up apply to it. `skippedText` is separate, because
/// a pending skip is shown with Undo until its time passes (D-01).
struct NextAlarmCardModel: Equatable {
    /// Short weekday and time of the next ring, for example "Tue 7:00 AM".
    var timeText: String
    /// The label of the alarm that rings next, "Alarm" when it has none.
    var label: String
    /// "Sunrise starts 6:40 AM" when the next alarm has a sunrise.
    var sunriseText: String?
    /// "Skipped Tue 7:00 AM" while a skip is pending.
    var skippedText: String?
    var skippedAlarmID: UUID?
    var upcomingAlarmID: UUID?
    var upcomingFireDate: Date?
    /// True inside the I'm Up window (D-03).
    var showsImUp: Bool
    var canSkip: Bool
    /// Why Skip Next is off, when the reason is a skip that is already pending.
    var skipHint: String?
    /// False when this device will not ring (Ring Alarms on This Device is off, or alarm permission is not
    /// granted), because Bedside Mode would then dim a screen for an alarm that cannot wake anyone.
    var canStartBedside: Bool
    /// The line under Start Bedside Mode: what it does, or why it is off when the toggle is the reason.
    var bedsideHint: String

    static let oneSkipHint = "One skip at a time"
    /// Shown only if every remaining occurrence is skipped, which a repeating alarm never reaches inside the
    /// 14 day window. It keeps the model total instead of crashing on an impossible state.
    static let nothingUpcomingText = "No upcoming alarm"

    /// Nil when there is neither an upcoming ring nor a pending skip, so the card is not shown.
    ///
    /// `labels` maps an alarm ID to its stored label. `handled` carries the occurrences already dismissed
    /// early, which the summary leaves out of the upcoming ring. `ringsOnThisDevice` and `alarmsAuthorized`
    /// decide whether Start Bedside Mode is on; both default to true so a caller that does not care compiles
    /// unchanged.
    static func make(
        alarms: [AlarmSpec],
        labels: [UUID: String],
        now: Date,
        calendar: Calendar,
        locale: Locale,
        handled: HandledOccurrences,
        ringsOnThisDevice: Bool = true,
        alarmsAuthorized: Bool = true
    ) -> NextAlarmCardModel? {
        guard
            let summary = nextAlarmSummary(specs: alarms, now: now, calendar: calendar, handled: handled)
        else {
            return nil
        }

        let upcoming = summary.upcoming
        let labelOwner = upcoming?.alarmID ?? summary.skipped?.alarmID
        let label = AlarmDraft.displayLabel(labelOwner.flatMap { labels[$0] } ?? "")

        return NextAlarmCardModel(
            timeText: upcoming.map { dayAndTime($0.fireDate, calendar: calendar, locale: locale) }
                ?? nothingUpcomingText,
            label: label,
            sunriseText: summary.sunriseStart.map {
                "Sunrise starts \(timeOnly($0, calendar: calendar, locale: locale))"
            },
            skippedText: summary.skipped.map {
                "Skipped \(dayAndTime($0.fireDate, calendar: calendar, locale: locale))"
            },
            skippedAlarmID: summary.skipped?.alarmID,
            upcomingAlarmID: upcoming?.alarmID,
            upcomingFireDate: upcoming?.fireDate,
            showsImUp: summary.isImUpAvailable,
            canSkip: summary.canSkip,
            skipHint: upcoming != nil && !summary.canSkip ? oneSkipHint : nil,
            canStartBedside: ringsOnThisDevice && alarmsAuthorized,
            // Only the toggle gets its own words. A denied permission is already explained by the schedule banner.
            bedsideHint: ringsOnThisDevice ? BedsideText.startButtonHint : BedsideText.ringOffHint
        )
    }

    // MARK: Formatting

    /// "Tue 7:00 AM": the short weekday and the short time, in the calendar's time zone and the locale.
    static func dayAndTime(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        let weekday = formatter(calendar: calendar, locale: locale)
        weekday.setLocalizedDateFormatFromTemplate("EEE")
        return "\(weekday.string(from: date)) \(timeOnly(date, calendar: calendar, locale: locale))"
    }

    /// "6:40 AM".
    static func timeOnly(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        let time = formatter(calendar: calendar, locale: locale)
        time.dateStyle = .none
        time.timeStyle = .short
        return time.string(from: date)
    }

    private static func formatter(calendar: Calendar, locale: Locale) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        return formatter
    }
}

import Foundation

// The full-screen "Are you up?" prompt for a Wake-Up Check (CHK-02).
//
// One rule decides whether the prompt exists: `activeWakeUpChecks`. The app shows the prompt if and only if
// this function lists a check the user has not set aside. Nothing remembers a notification tap, so opening
// Birdi from the notification, opening it by hand and a tap while it is already open all ask the same
// question and get the same answer. This file reads no clock and no `TimeZone.current`: the caller passes
// the moment.

/// A Wake-Up Check that is waiting for an answer right now.
public struct ActiveWakeUpCheck: Sendable, Hashable {
    public var alarmID: UUID
    /// The primary alarm's fire date, which keys the check.
    public var originalFireDate: Date
    /// When the "Are you up?" notification is due: the follow-up time minus the offset.
    public var notifyAt: Date
    /// When the follow-up AlarmKit alarm rings. The check is recorded as failed then.
    public var followUpAt: Date

    public init(alarmID: UUID, originalFireDate: Date, notifyAt: Date, followUpAt: Date) {
        self.alarmID = alarmID
        self.originalFireDate = originalFireDate
        self.notifyAt = notifyAt
        self.followUpAt = followUpAt
    }

    public var ref: OccurrenceRef {
        OccurrenceRef(alarmID: alarmID, originalFireDate: originalFireDate)
    }
}

/// The Wake-Up Checks that are active at `now`, soonest follow-up first (then alarm ID), one per occurrence.
///
/// An entry is active when all of these hold:
/// - it is a stored `.wakeUpCheck` entry;
/// - its alarm is in `specs` with the check on. The alarm's own `isEnabled` is not required, because a
///   one-time alarm switches itself off when it rings and its check lives on (the same rule the scheduler's
///   retention rule uses);
/// - the original ring time has passed (the notification time does not matter, so the prompt is there even
///   when the notification was cleared, tapped away or hidden by a Focus mode);
/// - the follow-up alarm has not rung yet;
/// - the occurrence has no recorded answer.
public func activeWakeUpChecks(
    entries: [ScheduledOccurrence],
    specs: [AlarmSpec],
    handled: HandledOccurrences,
    now: Date
) -> [ActiveWakeUpCheck] {
    let windows = unansweredCheckWindows(entries: entries, specs: specs, handled: handled).filter {
        // The start is the moment the original alarm rang, not the notification time. A person on Do Not
        // Disturb may never see the notification, and Birdi must still let them say they are up from inside
        // the app (user decision 2026-12-19, replacing the narrower start at the notification time).
        $0.originalFireDate <= now
            // The end is the follow-up time: the alarm rings then and the check is recorded as failed, so
            // "I'm up" must not be offered for it any more.
            && now < $0.followUpAt
    }

    let sorted = windows.sorted {
        if $0.followUpAt != $1.followUpAt { return $0.followUpAt < $1.followUpAt }
        if $0.alarmID != $1.alarmID { return $0.alarmID.uuidString < $1.alarmID.uuidString }
        return $0.originalFireDate < $1.originalFireDate
    }

    var seen = Set<OccurrenceRef>()
    return sorted.filter { seen.insert($0.ref).inserted }
}

/// The earliest moment still ahead of `now` at which a check that could become active starts being active (the
/// original ring time), or nil when none is. The app arms a timer for it, so a prompt opens at the start of the window even when Birdi is
/// already in the foreground and nobody taps the notification. It uses the same entries, alarms and answers
/// as `activeWakeUpChecks`, so it cannot disagree with it about which checks count.
public func nextWakeUpCheckStart(
    entries: [ScheduledOccurrence],
    specs: [AlarmSpec],
    handled: HandledOccurrences,
    now: Date
) -> Date? {
    unansweredCheckWindows(entries: entries, specs: specs, handled: handled)
        .map(\.originalFireDate)
        .filter { $0 > now }
        .min()
}

/// Every stored check entry whose alarm has the check on and whose occurrence has no recorded answer, with
/// its notification and follow-up times. The two public functions above filter these by time.
private func unansweredCheckWindows(
    entries: [ScheduledOccurrence],
    specs: [AlarmSpec],
    handled: HandledOccurrences
) -> [ActiveWakeUpCheck] {
    var checkEnabled = Set<UUID>()
    for spec in specs where spec.wakeUpCheckEnabled {
        checkEnabled.insert(spec.id)
    }

    var windows: [ActiveWakeUpCheck] = []
    for entry in entries {
        let occurrence = entry.occurrence
        guard occurrence.kind == .wakeUpCheck else { continue }
        guard checkEnabled.contains(occurrence.alarmID) else { continue }
        guard !handled.resolvedWakeUpChecks.contains(occurrence.ref) else { continue }
        let followUpAt = occurrence.fireDate
        windows.append(
            ActiveWakeUpCheck(
                alarmID: occurrence.alarmID,
                originalFireDate: occurrence.originalFireDate,
                notifyAt: followUpAt.addingTimeInterval(-WakeUpCheckTiming.alarmOffsetSeconds),
                followUpAt: followUpAt
            )
        )
    }
    return windows
}

/// The words on the prompt: plain English, no em dashes.
public struct WakeUpPromptText: Sendable, Equatable {
    public static let confirmTitle = "I'm up"
    public static let declineTitle = "Not yet"

    public var title: String
    /// "{name} rang at {time}."
    public var detail: String
    /// "A follow-up alarm rings at {time} unless you tell Birdi you are up."
    public var followUpLine: String

    public init(title: String, detail: String, followUpLine: String) {
        self.title = title
        self.detail = detail
        self.followUpLine = followUpLine
    }

    /// `label` is the alarm's label, used trimmed when it has text and "Your alarm" otherwise. Times are
    /// shown in the calendar's zone and the given locale.
    public static func make(
        label: String,
        ring: Date,
        followUp: Date,
        calendar: Calendar,
        locale: Locale
    ) -> WakeUpPromptText {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? "Your alarm" : trimmed
        return WakeUpPromptText(
            title: "Are you up?",
            detail: "\(name) rang at \(timeText(ring, calendar: calendar, locale: locale)).",
            followUpLine: "A follow-up alarm rings at \(timeText(followUp, calendar: calendar, locale: locale)) "
                + "unless you tell Birdi you are up."
        )
    }

    private static func timeText(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

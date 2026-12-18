import Foundation

// Telling the user when a time zone change moves an alarm to another day (SCHED-03).
//
// Birdi keeps an alarm at the same wall-clock time when the zone changes, so a one-time alarm whose time has
// already passed in the new zone moves to the next day, and it does not move back when the zone is restored.
// That must not be silent. This file finds those alarms and words the notice. It reads no clock and no
// `TimeZone.current`: the caller passes the moment and both calendars.
//
// Only an alarm whose next ring lands on a different calendar day is listed. Its time of day stays the
// same, so on the same calendar day the ring only shifts in absolute time, which every normal trip does to
// every alarm; listing them all would turn each trip into a wall of text (user decision, 2026-12-18).

/// One alarm whose next ring moved to a different calendar day because the time zone changed.
public struct TimeZoneRingChange: Sendable, Hashable, Codable {
    public var alarmID: UUID
    /// The alarm's label as stored. Empty when it has none.
    public var label: String
    /// The next ring in the old zone: the moment the alarm would have rung had the zone not changed.
    public var oldRing: Date
    /// The next ring in the new zone: the moment it rings now.
    public var newRing: Date

    public init(alarmID: UUID, label: String, oldRing: Date, newRing: Date) {
        self.alarmID = alarmID
        self.label = label
        self.oldRing = oldRing
        self.newRing = newRing
    }
}

/// The enabled alarms whose next ring falls on a different local calendar day in `newCalendar` than it did
/// in `oldCalendar`, soonest new ring first (then by alarm ID). An alarm with the same ring day, the same
/// instant, no ring in the 14 day window, or switched off is left out. The next ring is picked the way the
/// Next Alarm card picks it: a skipped occurrence and a primary dismissed early do not count.
public func timeZoneRingChanges(
    specs: [AlarmSpec],
    labels: [UUID: String],
    now: Date,
    oldCalendar: Calendar,
    newCalendar: Calendar,
    handled: HandledOccurrences
) -> [TimeZoneRingChange] {
    func nextRing(of spec: AlarmSpec, in calendar: Calendar) -> Date? {
        let end = windowEnd(from: now, policy: .standard, calendar: calendar)
        for primary in primaryOccurrences(for: spec, after: now, through: end, calendar: calendar) {
            if let skipped = spec.skippedOccurrence, skipped == primary.fireDate { continue }
            if handled.dismissedEarly.contains(primary.ref) { continue }
            return primary.fireDate
        }
        return nil
    }

    var changes: [TimeZoneRingChange] = []
    for spec in specs where spec.isEnabled {
        guard
            let oldRing = nextRing(of: spec, in: oldCalendar),
            let newRing = nextRing(of: spec, in: newCalendar),
            oldRing != newRing
        else { continue }

        let oldDay = oldCalendar.dateComponents([.year, .month, .day], from: oldRing)
        let newDay = newCalendar.dateComponents([.year, .month, .day], from: newRing)
        guard oldDay.year != newDay.year || oldDay.month != newDay.month || oldDay.day != newDay.day else {
            continue
        }
        changes.append(
            TimeZoneRingChange(alarmID: spec.id, label: labels[spec.id] ?? "", oldRing: oldRing, newRing: newRing)
        )
    }
    return changes.sorted {
        if $0.newRing != $1.newRing { return $0.newRing < $1.newRing }
        return $0.alarmID.uuidString < $1.alarmID.uuidString
    }
}

/// What Birdi tells the user after a time zone change: which alarms moved to another day, and the words for
/// the Home banner and the notification. Stored between launches, so it is `Codable`.
public struct TimeZoneChangeNotice: Sendable, Hashable, Codable {
    /// "<epoch seconds of detectedAt>.<old identifier>.<new identifier>". Names the notification, so one
    /// change gives one notification.
    public var id: String
    public var detectedAt: Date
    public var oldZoneIdentifier: String
    public var newZoneIdentifier: String
    public var changes: [TimeZoneRingChange]

    public init(
        detectedAt: Date,
        oldZoneIdentifier: String,
        newZoneIdentifier: String,
        changes: [TimeZoneRingChange]
    ) {
        let seconds = Int(detectedAt.timeIntervalSince1970.rounded(.down))
        self.id = "\(seconds).\(oldZoneIdentifier).\(newZoneIdentifier)"
        self.detectedAt = detectedAt
        self.oldZoneIdentifier = oldZoneIdentifier
        self.newZoneIdentifier = newZoneIdentifier
        self.changes = changes
    }

    /// Nil when no alarm moved, so there is nothing to tell.
    public static func make(
        changes: [TimeZoneRingChange],
        detectedAt: Date,
        oldZoneIdentifier: String,
        newZoneIdentifier: String
    ) -> TimeZoneChangeNotice? {
        guard !changes.isEmpty else { return nil }
        return TimeZoneChangeNotice(
            detectedAt: detectedAt,
            oldZoneIdentifier: oldZoneIdentifier,
            newZoneIdentifier: newZoneIdentifier,
            changes: changes
        )
    }

    /// The notice with only the changes whose new ring is still ahead, or nil when none is left. A change
    /// goes away at exactly its new ring.
    public func active(at now: Date) -> TimeZoneChangeNotice? {
        let remaining = changes.filter { $0.newRing > now }
        guard !remaining.isEmpty else { return nil }
        var copy = self
        copy.changes = remaining
        return copy
    }

    // MARK: Text (plain English, no em dashes)

    public var notificationTitle: String { "Time zone changed" }

    /// "Your time zone changed to Berlin."
    public func headline(locale: Locale) -> String {
        "Your time zone changed to \(Self.cityName(newZoneIdentifier))."
    }

    /// One line per change, in order.
    public func lines(locale: Locale) -> [String] {
        changes.map { line(for: $0, locale: locale) }
    }

    /// With one change, that change's line. With several, a short count that points at the app.
    public func notificationBody(locale: Locale) -> String {
        if changes.count == 1, let only = changes.first {
            return line(for: only, locale: locale)
        }
        return "\(headline(locale: locale)) \(changes.count) alarms now ring on a different day. Open Birdi for details."
    }

    /// "Berlin" for "Europe/Berlin", "Buenos Aires" for "America/Argentina/Buenos_Aires", "UTC" for "UTC".
    public static func cityName(_ identifier: String) -> String {
        let last = identifier.split(separator: "/").last.map(String.init) ?? identifier
        return last.replacingOccurrences(of: "_", with: " ")
    }

    private func line(for change: TimeZoneRingChange, locale: Locale) -> String {
        let oldZone = Self.zone(oldZoneIdentifier)
        let newZone = Self.zone(newZoneIdentifier)
        let newTime = Self.timeText(change.newRing, zone: newZone, locale: locale)
        let trimmed = change.label.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? "Your \(newTime) alarm" : trimmed
        let oldDay = Self.dayText(change.oldRing, zone: oldZone, locale: locale)
        let oldTime = Self.timeText(change.oldRing, zone: oldZone, locale: locale)
        let newDay = Self.dayText(change.newRing, zone: newZone, locale: locale)
        return "\(name) was set for \(oldDay) at \(oldTime). It now rings \(newDay) at \(newTime)."
    }

    /// An unknown identifier (for instance a stale stored one) reads as GMT instead of crashing.
    private static func zone(_ identifier: String) -> TimeZone {
        TimeZone(identifier: identifier) ?? TimeZone(secondsFromGMT: 0) ?? .gmt
    }

    private static func timeText(_ date: Date, zone: TimeZone, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = zone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    /// The weekday, month and day in the locale's order: "Tue, Dec 22" in en_US.
    private static func dayText(_ date: Date, zone: TimeZone, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = zone
        formatter.dateFormat = DateFormatter.dateFormat(fromTemplate: "EEEMMMd", options: 0, locale: locale)
        return formatter.string(from: date)
    }
}

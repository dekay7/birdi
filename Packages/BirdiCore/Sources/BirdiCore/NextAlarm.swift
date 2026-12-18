import Foundation

/// What the Next Alarm card shows (HOME-02).
///
/// `upcoming` is the single soonest real ring across all alarms. Skip Next and I'm Up act on that
/// occurrence only (D-04), so `sunriseStart`, `imUpWindowStart`, `isImUpAvailable` and `canSkip`
/// all describe `upcoming` and its alarm. `skipped` is the earliest pending skip across enabled
/// alarms, shown with Undo until its time passes (D-01).
public struct NextAlarmSummary: Sendable, Equatable {
    public var upcoming: Occurrence?
    public var sunriseStart: Date?
    public var imUpWindowStart: Date?
    public var isImUpAvailable: Bool
    public var canSkip: Bool
    public var skipped: Occurrence?

    public init(
        upcoming: Occurrence?,
        sunriseStart: Date?,
        imUpWindowStart: Date?,
        isImUpAvailable: Bool,
        canSkip: Bool,
        skipped: Occurrence?
    ) {
        self.upcoming = upcoming
        self.sunriseStart = sunriseStart
        self.imUpWindowStart = imUpWindowStart
        self.isImUpAvailable = isImUpAvailable
        self.canSkip = canSkip
        self.skipped = skipped
    }
}

/// Summary for the Next Alarm card, or nil when there is neither an upcoming ring nor a pending skip.
public func nextAlarmSummary(
    specs: [AlarmSpec],
    now: Date,
    calendar: Calendar,
    handled: HandledOccurrences
) -> NextAlarmSummary? {
    let end = windowEnd(from: now, policy: .standard, calendar: calendar)
    let enabled = specs.filter(\.isEnabled)

    func earlier(_ a: Occurrence, _ b: Occurrence) -> Bool {
        if a.fireDate != b.fireDate { return a.fireDate < b.fireDate }
        return a.alarmID.uuidString < b.alarmID.uuidString
    }

    var upcoming: (occurrence: Occurrence, spec: AlarmSpec)?
    for spec in enabled {
        for primary in primaryOccurrences(for: spec, after: now, through: end, calendar: calendar) {
            if let skipped = spec.skippedOccurrence, skipped == primary.fireDate { continue }
            if handled.dismissedEarly.contains(primary.ref) { continue }
            if upcoming == nil || earlier(primary, upcoming!.occurrence) {
                upcoming = (primary, spec)
            }
            // Occurrences are sorted, so the first eligible one is this spec's soonest.
            break
        }
    }

    var skipped: Occurrence?
    for spec in enabled {
        guard let date = spec.skippedOccurrence, date > now else { continue }
        let candidate = Occurrence(alarmID: spec.id, fireDate: date, kind: .primary, originalFireDate: date)
        if skipped == nil || earlier(candidate, skipped!) {
            skipped = candidate
        }
    }

    guard upcoming != nil || skipped != nil else { return nil }

    guard let upcoming else {
        return NextAlarmSummary(
            upcoming: nil, sunriseStart: nil, imUpWindowStart: nil,
            isImUpAvailable: false, canSkip: false, skipped: skipped
        )
    }

    let fireDate = upcoming.occurrence.fireDate
    let spec = upcoming.spec
    return NextAlarmSummary(
        upcoming: upcoming.occurrence,
        sunriseStart: spec.sunriseEnabled
            ? fireDate.addingTimeInterval(-Double(spec.sunriseDurationMinutes) * 60)
            : nil,
        imUpWindowStart: imUpWindowStart(fireDate: fireDate, spec: spec),
        isImUpAvailable: isImUpAvailable(now: now, fireDate: fireDate, spec: spec),
        canSkip: canSkipNext(spec, now: now),
        skipped: skipped
    )
}

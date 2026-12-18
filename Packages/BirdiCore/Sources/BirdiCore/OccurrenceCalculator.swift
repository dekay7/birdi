import Foundation

/// Rolling-window configuration. The caps are configuration because the FND-07
/// spike measures the real AlarmKit ceiling.
public struct WindowPolicy: Sendable, Hashable {
    public var windowDays: Int
    public var maxScheduledAlarms: Int
    public var maxWakeUpChecks: Int

    public init(windowDays: Int, maxScheduledAlarms: Int, maxWakeUpChecks: Int) {
        self.windowDays = windowDays
        self.maxScheduledAlarms = maxScheduledAlarms
        self.maxWakeUpChecks = maxWakeUpChecks
    }

    public static let standard = WindowPolicy(windowDays: 14, maxScheduledAlarms: 64, maxWakeUpChecks: 32)
}

/// The first wall-clock match for `hour:minute` strictly after `after`.
///
/// Spring forward: a time inside the skipped hour fires at the jump (2:30 becomes 3:00).
/// Fall back: a repeated time fires once, at its first occurrence.
/// `hour` is clamped to 0...23 and `minute` to 0...59 (threat T-01-01).
public func nextFireDate(after: Date, hour: Int, minute: Int, weekday: Int?, calendar: Calendar) -> Date? {
    var components = DateComponents(
        hour: min(max(hour, 0), 23),
        minute: min(max(minute, 0), 59),
        second: 0
    )
    components.weekday = weekday
    return calendar.nextDate(
        after: after,
        matching: components,
        matchingPolicy: .nextTime,
        repeatedTimePolicy: .first
    )
}

/// End of the rolling window: `now` plus `windowDays` calendar days. Never adds seconds.
public func windowEnd(from now: Date, policy: WindowPolicy, calendar: Calendar) -> Date {
    calendar.date(byAdding: .day, value: policy.windowDays, to: now)
        ?? now.addingTimeInterval(Double(policy.windowDays) * 86_400)
}

/// All `.primary` occurrences of `spec` with `now < fireDate <= end`, sorted by fire date.
public func primaryOccurrences(
    for spec: AlarmSpec,
    after now: Date,
    through end: Date,
    calendar: Calendar
) -> [Occurrence] {
    guard spec.isEnabled else { return [] }

    func make(_ date: Date) -> Occurrence {
        Occurrence(alarmID: spec.id, fireDate: date, kind: .primary, originalFireDate: date)
    }

    if spec.isOneTime {
        guard let date = nextFireDate(
            after: now, hour: spec.hour, minute: spec.minute, weekday: nil, calendar: calendar
        ), date <= end else {
            return []
        }
        return [make(date)]
    }

    // Drop out-of-range weekdays (T-01-01), then deduplicate.
    let weekdays = Set(spec.repeatDays.filter { (1...7).contains($0) }).sorted()
    var dates = Set<Date>()
    for weekday in weekdays {
        var cursor = now
        while let next = nextFireDate(
            after: cursor, hour: spec.hour, minute: spec.minute, weekday: weekday, calendar: calendar
        ), next <= end {
            // Guard against a non-advancing cursor so the loop always terminates.
            guard next > cursor else { break }
            dates.insert(next)
            cursor = next
        }
    }
    return dates.sorted().map(make)
}

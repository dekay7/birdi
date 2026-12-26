import Foundation

/// Occurrences the user already dealt with, which must not be scheduled again.
public struct HandledOccurrences: Sendable, Equatable {
    /// Primaries dismissed early. The primary is dropped; its Wake-Up Check stays
    /// because the check is keyed to the original time.
    public var dismissedEarly: Set<OccurrenceRef>
    /// Wake-Up Checks already answered. Only the check is dropped.
    public var resolvedWakeUpChecks: Set<OccurrenceRef>

    public init(
        dismissedEarly: Set<OccurrenceRef> = [],
        resolvedWakeUpChecks: Set<OccurrenceRef> = []
    ) {
        self.dismissedEarly = dismissedEarly
        self.resolvedWakeUpChecks = resolvedWakeUpChecks
    }

    public static let none = HandledOccurrences()
}

/// One occurrence that is currently scheduled with AlarmKit on this device.
public struct ScheduledOccurrence: Sendable, Hashable, Codable {
    public var alarmKitID: UUID
    public var occurrence: Occurrence

    public var signature: String?

    public init(alarmKitID: UUID, occurrence: Occurrence, signature: String? = nil) {
        self.alarmKitID = alarmKitID
        self.occurrence = occurrence
        self.signature = signature
    }

    public var wasScheduledWithChallenge: Bool { false }
}

public func alarmSignature(label: String, toneID: String, sunriseMinutes: Int?, hasChallenge: Bool) -> String { "" }

public struct ResyncPlan: Sendable, Equatable {
    public var toCancel: [ScheduledOccurrence]
    public var toSchedule: [Occurrence]
    public var unchanged: [ScheduledOccurrence]
    public var toReplace: [ScheduledOccurrence]

    public init(
        toCancel: [ScheduledOccurrence], toSchedule: [Occurrence], unchanged: [ScheduledOccurrence],
        toReplace: [ScheduledOccurrence] = []
    ) {
        self.toReplace = toReplace
        self.toCancel = toCancel
        self.toSchedule = toSchedule
        self.unchanged = unchanged
    }
}

// Stable order: fireDate, then alarmID.uuidString, then kind raw value.
private func occurrenceOrder(_ a: Occurrence, _ b: Occurrence) -> Bool {
    if a.fireDate != b.fireDate { return a.fireDate < b.fireDate }
    let ids = (a.alarmID.uuidString, b.alarmID.uuidString)
    if ids.0 != ids.1 { return ids.0 < ids.1 }
    return a.kind.rawValue < b.kind.rawValue
}

/// The set of occurrences that should be scheduled right now.
///
/// 1. Every enabled spec contributes its primaries inside `now < fireDate <= windowEnd`.
/// 2. A primary equal to the spec's `skippedOccurrence` is removed together with its check.
/// 3. A primary in `handled.dismissedEarly` is removed, but its check is still eligible.
/// 4. The nearest `policy.maxScheduledAlarms` primaries are kept.
/// 5. With `includeWakeUpChecks`, a `.wakeUpCheck` is added at `alarmAt` for each kept (or early
///    dismissed) primary of a spec with `wakeUpCheckEnabled`, nearest first, up to
///    `policy.maxWakeUpChecks` and never past `policy.maxScheduledAlarms` in total.
public func desiredOccurrences(
    specs: [AlarmSpec],
    now: Date,
    calendar: Calendar,
    policy: WindowPolicy,
    handled: HandledOccurrences,
    includeWakeUpChecks: Bool
) -> [Occurrence] {
    let end = windowEnd(from: now, policy: policy, calendar: calendar)
    let maxPrimaries = max(policy.maxScheduledAlarms, 0)

    var active: [Occurrence] = []          // primaries that will ring
    var dismissed: [Occurrence] = []       // primaries dismissed early (check only)
    var specByID: [UUID: AlarmSpec] = [:]

    for spec in specs where spec.isEnabled {
        specByID[spec.id] = spec
        for primary in primaryOccurrences(for: spec, after: now, through: end, calendar: calendar) {
            if let skipped = spec.skippedOccurrence, skipped == primary.fireDate { continue }
            if handled.dismissedEarly.contains(primary.ref) {
                dismissed.append(primary)
            } else {
                active.append(primary)
            }
        }
    }

    active.sort(by: occurrenceOrder)
    let truncated = active.count > maxPrimaries
    let kept = Array(active.prefix(maxPrimaries))

    var result = kept
    if includeWakeUpChecks {
        // Early-dismissed primaries only count inside the kept range, so a cap cannot
        // pull a check in from beyond the nearest primaries.
        var candidates = kept
        let cutoff = truncated ? kept.last?.fireDate : nil
        candidates += dismissed.filter { cutoff == nil || $0.fireDate <= cutoff! }
        candidates.sort(by: occurrenceOrder)

        var checks: [Occurrence] = []
        for primary in candidates {
            if checks.count >= policy.maxWakeUpChecks { break }
            if kept.count + checks.count >= policy.maxScheduledAlarms { break }
            guard let spec = specByID[primary.alarmID], spec.wakeUpCheckEnabled else { continue }
            if handled.resolvedWakeUpChecks.contains(primary.ref) { continue }
            let times = wakeUpCheckTimes(originalFire: primary.fireDate, delayMinutes: spec.wakeUpCheckDelayMinutes)
            checks.append(
                Occurrence(
                    alarmID: primary.alarmID,
                    fireDate: times.alarmAt,
                    kind: .wakeUpCheck,
                    originalFireDate: primary.fireDate
                )
            )
        }
        result += checks
    }

    result.sort(by: occurrenceOrder)
    return result
}

/// Pure diff between what should be scheduled and what is. Keyed on `(alarmID, fireDate, kind)`,
/// never on the AlarmKit ID, so a time zone change (new absolute instant) becomes one cancel plus
/// one schedule.
public func resyncPlan(
    desired: [Occurrence], scheduled: [ScheduledOccurrence], signatures: [OccurrenceKey: String] = [:],
    now: Date? = nil
) -> ResyncPlan {
    let desiredKeys = Set(desired.map(\.key))

    var seen = Set<OccurrenceKey>()
    var toCancel: [ScheduledOccurrence] = []
    var unchanged: [ScheduledOccurrence] = []
    for entry in scheduled {
        let key = entry.occurrence.key
        if desiredKeys.contains(key), seen.insert(key).inserted {
            unchanged.append(entry)
        } else {
            // Not desired any more, or a duplicate of an entry already kept.
            toCancel.append(entry)
        }
    }

    var queued = Set<OccurrenceKey>()
    var toSchedule: [Occurrence] = []
    for occurrence in desired where !seen.contains(occurrence.key) {
        if queued.insert(occurrence.key).inserted {
            toSchedule.append(occurrence)
        }
    }

    func scheduledOrder(_ a: ScheduledOccurrence, _ b: ScheduledOccurrence) -> Bool {
        if occurrenceOrder(a.occurrence, b.occurrence) { return true }
        if occurrenceOrder(b.occurrence, a.occurrence) { return false }
        return a.alarmKitID.uuidString < b.alarmKitID.uuidString
    }

    return ResyncPlan(
        toCancel: toCancel.sorted(by: scheduledOrder),
        toSchedule: toSchedule.sorted(by: occurrenceOrder),
        unchanged: unchanged.sorted(by: scheduledOrder)
    )
}

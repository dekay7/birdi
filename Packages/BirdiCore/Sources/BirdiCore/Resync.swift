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

    /// What the alarm showed and played when it was scheduled. Nil for entries of an older build. Optional,
    /// because the stored array is decoded all or nothing.
    public var signature: String?

    public init(alarmKitID: UUID, occurrence: Occurrence, signature: String? = nil) {
        self.alarmKitID = alarmKitID
        self.occurrence = occurrence
        self.signature = signature
    }

    /// How this alarm was scheduled, whatever is saved now. A backup only ever exists for a challenge.
    public var wasScheduledWithChallenge: Bool {
        if occurrence.kind == .backup { return true }
        guard let signature,
            let parts = try? JSONDecoder().decode([String].self, from: Data(signature.utf8)),
            parts.count == 5, parts[0] == presentationVersion
        else { return false }
        return parts[4] == "1"
    }
}

/// Raised when what an alarm shows changes for every alarm, so those already scheduled are replaced once. "2" is
/// the "Open challenge" button.
private let presentationVersion = "2"

/// Everything of an alarm that its AlarmKit alarm carries besides the time. Encoded as a JSON array, so no
/// label can be mistaken for a separator.
public func alarmSignature(label: String, toneID: String, sunriseMinutes: Int?, hasChallenge: Bool) -> String {
    let parts = [
        presentationVersion, label, toneID, sunriseMinutes.map(String.init) ?? "", hasChallenge ? "1" : "0",
    ]
    // An array of strings always encodes.
    let data = (try? JSONEncoder().encode(parts)) ?? Data()
    return String(decoding: data, as: UTF8.self)
}

public struct ResyncPlan: Sendable, Equatable {
    public var toCancel: [ScheduledOccurrence]
    public var toSchedule: [Occurrence]
    public var unchanged: [ScheduledOccurrence]
    /// Still due at the same time, but scheduled with an outdated signature. Schedule the new alarm before
    /// cancelling the old one.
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

/// Entries this close to ringing are left as they are: replacing one could miss its ring.
private let replacementMargin: TimeInterval = 120

/// Pure diff between what should be scheduled and what is. Keyed on `(alarmID, fireDate, kind)`,
/// never on the AlarmKit ID, so a time zone change (new absolute instant) becomes one cancel plus
/// one schedule.
///
/// An entry whose key is wanted but whose signature differs from `signatures` goes to `toReplace`, unless it is
/// due within `replacementMargin` of `now`. `toSchedule` has every primary and check before the first backup, so
/// that backups never take the room of an alarm.
public func resyncPlan(
    desired: [Occurrence], scheduled: [ScheduledOccurrence], signatures: [OccurrenceKey: String] = [:],
    now: Date? = nil
) -> ResyncPlan {
    let desiredKeys = Set(desired.map(\.key))

    var seen = Set<OccurrenceKey>()
    var toCancel: [ScheduledOccurrence] = []
    var unchanged: [ScheduledOccurrence] = []
    var toReplace: [ScheduledOccurrence] = []
    for entry in scheduled {
        let key = entry.occurrence.key
        if desiredKeys.contains(key), seen.insert(key).inserted {
            let isOutdated = signatures[key].map { $0 != entry.signature } ?? false
            let isAboutToRing = now.map { entry.occurrence.fireDate.timeIntervalSince($0) <= replacementMargin } ?? false
            if isOutdated, !isAboutToRing {
                toReplace.append(entry)
            } else {
                unchanged.append(entry)
            }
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
        toSchedule: toSchedule.sorted {
            let isBackup = ($0.kind == .backup, $1.kind == .backup)
            if isBackup.0 != isBackup.1 { return isBackup.1 }
            return occurrenceOrder($0, $1)
        },
        unchanged: unchanged.sorted(by: scheduledOrder),
        toReplace: toReplace.sorted(by: scheduledOrder)
    )
}

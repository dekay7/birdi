import Foundation

/// State of an alarm in AlarmKit's live set, reduced to what reconciliation needs.
public enum LiveAlarmState: String, Sendable, Codable {
    case scheduled
    case alerting
    case other
}

/// One alarm AlarmKit reports as still alive. `id` is the AlarmKit ID.
public struct LiveAlarm: Sendable, Hashable {
    public var id: UUID
    public var state: LiveAlarmState

    public init(id: UUID, state: LiveAlarmState) {
        self.id = id
        self.state = state
    }
}

/// How the scheduled occurrences split once AlarmKit's live set is taken into account.
///
/// Callers must never cancel `protected` entries: cancelling an alerting alarm would silence it,
/// which breaks the core value of the app. `future` is the only input to `resyncPlan`
/// (as its `scheduled` argument); the other buckets feed history, notifications and one-time
/// auto-disable instead.
public struct ReconcileResult: Sendable, Equatable {
    /// Live, not yet due, and not alerting. Safe to diff and cancel.
    public var future: [ScheduledOccurrence]
    /// Alerting, or live but already past its fire time (late firing). Never cancel these.
    public var protected: [ScheduledOccurrence]
    /// `.primary` entries gone from AlarmKit after their fire time and not yet recorded.
    public var dismissed: [ScheduledOccurrence]
    /// `.wakeUpCheck` entries gone after their fire time with no recorded answer.
    public var unansweredWakeUpChecks: [ScheduledOccurrence]
    /// Not live although still in the future, so the diff should schedule them again.
    public var vanished: [ScheduledOccurrence]
    /// One-time alarms whose primary rang or is ringing, to be switched off (SCHED-05).
    public var oneTimeAlarmIDsToDisable: Set<UUID>

    public init(
        future: [ScheduledOccurrence],
        protected: [ScheduledOccurrence],
        dismissed: [ScheduledOccurrence],
        unansweredWakeUpChecks: [ScheduledOccurrence],
        vanished: [ScheduledOccurrence],
        oneTimeAlarmIDsToDisable: Set<UUID>
    ) {
        self.future = future
        self.protected = protected
        self.dismissed = dismissed
        self.unansweredWakeUpChecks = unansweredWakeUpChecks
        self.vanished = vanished
        self.oneTimeAlarmIDsToDisable = oneTimeAlarmIDsToDisable
    }
}

/// Turn AlarmKit's live alarm set into dismissals, unanswered checks and one-time auto-disables.
///
/// AlarmKit's alarm list replays on every launch and may lag, so it is not a one-shot event
/// stream: dismissals deduplicate on `OccurrenceRef` through `recordedPrimaries`, and a one-time
/// alarm keeps being reported for disabling until it is actually off (threat T-01-04).
///
/// For each scheduled entry, in order:
/// 1. live and (alerting or `fireDate <= now`) -> `protected`
/// 2. live -> `future`
/// 3. not live and `fireDate > now` -> `vanished`
/// 4. not live and past: `.primary` -> `dismissed` unless in `recordedPrimaries`;
///    `.wakeUpCheck` -> `unansweredWakeUpChecks` unless in `resolvedWakeUpChecks`;
///    `.backup` -> nothing
public func reconcile(
    scheduled: [ScheduledOccurrence],
    live: [LiveAlarm],
    specs: [AlarmSpec],
    now: Date,
    recordedPrimaries: Set<OccurrenceRef>,
    resolvedWakeUpChecks: Set<OccurrenceRef>
) -> ReconcileResult {
    let liveByID = Dictionary(live.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let specsByID = Dictionary(specs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    var future: [ScheduledOccurrence] = []
    var protected: [ScheduledOccurrence] = []
    var dismissed: [ScheduledOccurrence] = []
    var unanswered: [ScheduledOccurrence] = []
    var vanished: [ScheduledOccurrence] = []
    var oneTimeToDisable = Set<UUID>()

    for entry in scheduled {
        let occurrence = entry.occurrence
        let isDue = occurrence.fireDate <= now
        let liveAlarm = liveByID[entry.alarmKitID]
        let isAlerting = liveAlarm?.state == .alerting

        if occurrence.kind == .primary,
           isDue || isAlerting,
           specsByID[occurrence.alarmID]?.isOneTime == true {
            oneTimeToDisable.insert(occurrence.alarmID)
        }

        if liveAlarm != nil {
            if isAlerting || isDue {
                protected.append(entry)
            } else {
                future.append(entry)
            }
        } else if !isDue {
            vanished.append(entry)
        } else {
            switch occurrence.kind {
            case .primary:
                if !recordedPrimaries.contains(occurrence.ref) { dismissed.append(entry) }
            case .backup:
                // A backup only repeats its alarm: nothing to record.
                break
            case .wakeUpCheck:
                if !resolvedWakeUpChecks.contains(occurrence.ref) { unanswered.append(entry) }
            }
        }
    }

    func order(_ a: ScheduledOccurrence, _ b: ScheduledOccurrence) -> Bool {
        let x = a.occurrence
        let y = b.occurrence
        if x.fireDate != y.fireDate { return x.fireDate < y.fireDate }
        if x.alarmID.uuidString != y.alarmID.uuidString { return x.alarmID.uuidString < y.alarmID.uuidString }
        if x.kind != y.kind { return x.kind.rawValue < y.kind.rawValue }
        return a.alarmKitID.uuidString < b.alarmKitID.uuidString
    }

    return ReconcileResult(
        future: future.sorted(by: order),
        protected: protected.sorted(by: order),
        dismissed: dismissed.sorted(by: order),
        unansweredWakeUpChecks: unanswered.sorted(by: order),
        vanished: vanished.sorted(by: order),
        oneTimeAlarmIDsToDisable: oneTimeToDisable
    )
}

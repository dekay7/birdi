import BirdiShared
import Foundation
import SwiftData

/// Turns what AlarmKit reports into wake history (ACT-03) and switches one-time alarms off after they ring
/// (SCHED-05).
///
/// AlarmKit gives no "this alarm was dismissed" event. It only lists the alarms that are still alive, and
/// that list replays on every launch and can lag (RESEARCH Pitfall 7). So the recorder never reacts to a
/// single event. The scheduler runs BirdiCore's `reconcile` on every pass, and `handle` receives its result:
///
/// - `dismissed`: a primary that rang and is gone. One `WakeRecord` is upserted by (alarm ID, scheduled
///   time), so a replay finds the row it already wrote and adds nothing (T-01-22).
/// - `unansweredWakeUpChecks`: the check alarm rang and nobody answered, so the record gets
///   `wakeUpCheckPassed = false`.
/// - `oneTimeAlarmIDsToDisable`: those alarms get `isEnabled = false`; the row stays.
///
/// Dismissal time: AlarmKit does not report when the user stopped an alarm. If this process watched the
/// alarm alerting (`noteLive`), the dismissal was seen roughly now, so `dismissedTime` is the time the pass
/// ran. If the app never saw it ring (it was not running), the best honest value is the fire time.
@MainActor
final class AlarmEventRecorder {
    /// How far back `handledOccurrences` looks. Early dismissals and answered checks matter only while the
    /// occurrence can still be in the schedule window.
    static let handledLookback: TimeInterval = 2 * 86_400
    /// How far back `recordedPrimaries` looks. This outlasts the 14 day window plus the late firings
    /// AlarmKit can replay.
    static let recordedLookback: TimeInterval = 15 * 86_400

    /// The reason the last save failed, or nil when it worked.
    private(set) var lastSaveError: String?

    private let modelContext: ModelContext
    private let now: () -> Date
    /// Weak because the library already reaches this recorder through the scheduler's hooks.
    private weak var library: AlarmLibrary?
    /// First time this process saw each AlarmKit ID alerting.
    private var firstSeenAlerting: [UUID: Date] = [:]

    init(modelContext: ModelContext, now: @escaping () -> Date) {
        self.modelContext = modelContext
        self.now = now
    }

    /// Hooks the recorder into the scheduler. Plan 01-12 calls this once at startup.
    func install(on scheduler: AlarmScheduler, library: AlarmLibrary) {
        self.library = library
        scheduler.eventHandler = { [self] result in await self.handle(result) }
        scheduler.handledProvider = { [self] in self.handledOccurrences() }
        scheduler.recordedPrimariesProvider = { [self] in self.recordedPrimaries() }
        scheduler.liveObserver = { [self] live in self.noteLive(live) }
    }

    /// Remembers the first time each alarm was seen alerting.
    func noteLive(_ live: [LiveAlarm]) {
        let seenAt = now()
        for alarm in live where alarm.state == .alerting && firstSeenAlerting[alarm.id] == nil {
            firstSeenAlerting[alarm.id] = seenAt
        }
    }

    /// Applies one reconcile result. Safe to call with the same result again: nothing is inserted twice and
    /// nothing already answered is overwritten.
    func handle(_ result: ReconcileResult) async {
        let handledAt = now()
        var changed = false
        // Rows created in this call, so a primary and its check in the same result share one record.
        var touched: [OccurrenceRef: WakeRecord] = [:]

        func record(for ref: OccurrenceRef) -> WakeRecord? {
            if let known = touched[ref] { return known }
            let found = (try? modelContext.fetch(
                WakeRecord.matching(alarmID: ref.alarmID, scheduledTime: ref.originalFireDate)
            ))?.first
            if let found { touched[ref] = found }
            return found
        }

        for entry in result.dismissed where entry.occurrence.kind == .primary {
            let occurrence = entry.occurrence
            let ref = occurrence.ref
            if record(for: ref) == nil {
                let sawItRing = firstSeenAlerting[entry.alarmKitID] != nil
                let row = WakeRecord(
                    alarmID: occurrence.alarmID,
                    scheduledTime: occurrence.originalFireDate,
                    dismissedTime: sawItRing ? handledAt : occurrence.fireDate,
                    dismissedEarly: false
                )
                modelContext.insert(row)
                touched[ref] = row
                changed = true
            }
            firstSeenAlerting[entry.alarmKitID] = nil
        }

        for entry in result.unansweredWakeUpChecks where entry.occurrence.kind == .wakeUpCheck {
            let occurrence = entry.occurrence
            let ref = occurrence.ref
            var row = record(for: ref)
            if row == nil {
                // The primary was never recorded (for instance it was dismissed while the app was not
                // running and has since aged out). Keep the check result on a row of its own.
                let created = WakeRecord(
                    alarmID: occurrence.alarmID,
                    scheduledTime: occurrence.originalFireDate,
                    dismissedTime: occurrence.originalFireDate,
                    dismissedEarly: false
                )
                modelContext.insert(created)
                touched[ref] = created
                row = created
                changed = true
            }
            // The check runs once only (CHK-02): an answer already stored is never overwritten.
            if let row, row.wakeUpCheckPassed == nil {
                row.wakeUpCheckPassed = false
                changed = true
            }
            firstSeenAlerting[entry.alarmKitID] = nil
        }

        if !result.oneTimeAlarmIDsToDisable.isEmpty {
            let alarms = (try? modelContext.fetch(FetchDescriptor<WakeAlarm>())) ?? []
            for alarm in alarms where result.oneTimeAlarmIDsToDisable.contains(alarm.id) && alarm.isEnabled {
                alarm.isEnabled = false
                changed = true
            }
        }

        // An expired skip is cleared on the first pass after it passes (ACT-01).
        library?.clearExpiredSkips()

        if changed {
            do {
                try modelContext.save()
                lastSaveError = nil
            } catch {
                lastSaveError = error.localizedDescription
            }
        }
    }

    /// Occurrences the user already dealt with, for `desiredOccurrences`: early dismissals, and Wake-Up
    /// Checks that have an answer. Only recent rows count, which keeps the fetch small.
    func handledOccurrences() -> HandledOccurrences {
        let rows = recentRecords(lookback: Self.handledLookback)
        return HandledOccurrences(
            dismissedEarly: Set(rows.filter(\.dismissedEarly).map(\.occurrenceRef)),
            resolvedWakeUpChecks: Set(rows.filter { $0.wakeUpCheckPassed != nil }.map(\.occurrenceRef))
        )
    }

    /// Primaries that already have a wake record, which `reconcile` skips so a replayed dismissal is not
    /// recorded again.
    func recordedPrimaries() -> Set<OccurrenceRef> {
        Set(recentRecords(lookback: Self.recordedLookback).map(\.occurrenceRef))
    }

    /// Records whose scheduled time is no older than `lookback`. There is no upper bound: an I'm Up record
    /// belongs to an occurrence that has not fired yet.
    private func recentRecords(lookback: TimeInterval) -> [WakeRecord] {
        let cutoff = now().addingTimeInterval(-lookback)
        let descriptor = FetchDescriptor<WakeRecord>(
            predicate: #Predicate<WakeRecord> { $0.scheduledTime >= cutoff }
        )
        return (try? modelContext.fetch(descriptor)) ?? []
    }
}

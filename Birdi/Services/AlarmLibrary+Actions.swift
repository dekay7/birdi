import BirdiShared
import Foundation
import SwiftData

// The BirdiCore rules share their names with the methods below (`skipNext`, `undoSkip`). Inside an
// `AlarmLibrary` method a bare `skipNext(...)` finds the method first and does not compile, so the rules
// are called through these file-level wrappers.

private func skipNextRule(_ spec: AlarmSpec, now: Date, calendar: Calendar) -> AlarmSpec {
    skipNext(spec, now: now, calendar: calendar)
}

private func undoSkipRule(_ spec: AlarmSpec) -> AlarmSpec {
    undoSkip(spec)
}

/// The quick actions on a single occurrence: Skip Next with Undo, and I'm Up. Each one saves first and then
/// resyncs, like every other library change, so what rings always follows what is stored.
extension AlarmLibrary {
    /// Skips the next occurrence of a repeating alarm, or turns a one-time alarm off (ACT-01, D-04).
    ///
    /// Only that single occurrence changes: the BirdiCore rule stores its fire date in `skippedOccurrence`,
    /// and the resync cancels just that one. Nothing happens when a skip is already pending.
    @discardableResult
    func skipNext(_ alarm: WakeAlarm) async -> Bool {
        let now = scheduler.now()
        let current = alarm.spec
        guard canSkipNext(current, now: now) else { return false }

        let skipped = skipNextRule(current, now: now, calendar: scheduler.calendar())
        alarm.skippedOccurrence = skipped.skippedOccurrence
        alarm.isEnabled = skipped.isEnabled
        save()
        await scheduler.resyncAll(reason: .edit)
        return true
    }

    /// Takes a pending skip back. The occurrence returns to the schedule on the resync (D-01).
    @discardableResult
    func undoSkip(_ alarm: WakeAlarm) async -> Bool {
        alarm.skippedOccurrence = undoSkipRule(alarm.spec).skippedOccurrence
        save()
        await scheduler.resyncAll(reason: .edit)
        return true
    }

    /// "I'm Up": the user is already awake, so the alarm at `fireDate` should not ring (ACT-02, ACT-03).
    ///
    /// Returns false, changing nothing, when the I'm Up window is not open (D-03). Otherwise it stores a
    /// `WakeRecord` marked `dismissedEarly` with the tap time, switches a one-time alarm off, saves, and
    /// resyncs. The resync cancels that occurrence because the recorder now reports it as dismissed early,
    /// while its Wake-Up Check and every later occurrence stay scheduled.
    func imUp(_ alarm: WakeAlarm, occurrence fireDate: Date) async -> Bool {
        let now = scheduler.now()
        guard isImUpAvailable(now: now, fireDate: fireDate, spec: alarm.spec) else { return false }

        let existing = (try? modelContext.fetch(WakeRecord.matching(alarmID: alarm.id, scheduledTime: fireDate)))?.first
        if let existing {
            existing.dismissedEarly = true
            existing.dismissedTime = now
        } else {
            modelContext.insert(
                WakeRecord(alarmID: alarm.id, scheduledTime: fireDate, dismissedTime: now, dismissedEarly: true)
            )
        }
        if alarm.spec.isOneTime {
            alarm.isEnabled = false
        }
        save()
        await scheduler.resyncAll(reason: .edit)
        return true
    }

    /// Clears every skip whose time has passed (ACT-01). Saves only when something changed.
    func clearExpiredSkips() {
        let now = scheduler.now()
        let alarms = (try? modelContext.fetch(FetchDescriptor<WakeAlarm>())) ?? []
        var changed = false
        for alarm in alarms where alarm.skippedOccurrence != nil {
            let cleared = clearingExpiredSkip(alarm.spec, now: now)
            if cleared.skippedOccurrence != alarm.skippedOccurrence {
                alarm.skippedOccurrence = cleared.skippedOccurrence
                changed = true
            }
        }
        if changed { save() }
    }
}

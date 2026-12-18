import Foundation
import SwiftData

extension WakeAlarm {
    /// Creates an alarm from an editor draft. The draft is validated first.
    public convenience init(draft: AlarmDraft) {
        self.init()
        apply(draft)
    }

    /// Every editable field as an `AlarmDraft`.
    public var draft: AlarmDraft {
        AlarmDraft(
            label: label,
            hour: hour,
            minute: minute,
            repeatDays: repeatDays,
            isEnabled: isEnabled,
            sunrise: sunrise,
            audio: audio,
            heavySleeper: heavySleeper,
            wakeUpCheckEnabled: wakeUpCheckEnabled,
            wakeUpCheckDelayMinutes: wakeUpCheckDelayMinutes
        )
    }

    /// Writes `draft.validated()` into every editable field. `skippedOccurrence` is left alone:
    /// clearing it is the caller's rule (plan 01-03).
    public func apply(_ draft: AlarmDraft) {
        let valid = draft.validated()
        label = valid.label
        hour = valid.hour
        minute = valid.minute
        repeatDays = valid.repeatDays
        isEnabled = valid.isEnabled
        sunrise = valid.sunrise
        audio = valid.audio
        heavySleeper = valid.heavySleeper
        wakeUpCheckEnabled = valid.wakeUpCheckEnabled
        wakeUpCheckDelayMinutes = valid.wakeUpCheckDelayMinutes
    }

    /// The value the scheduler consumes.
    public var spec: AlarmSpec {
        draft.spec(id: id, skippedOccurrence: skippedOccurrence)
    }
}

extension WakeRecord {
    /// Finds the stored records for one occurrence. The store never merges rows, so callers
    /// fetch with this descriptor and update the match instead of inserting a duplicate.
    public static func matching(alarmID: UUID, scheduledTime: Date) -> FetchDescriptor<WakeRecord> {
        let targetAlarm = alarmID
        let targetTime = scheduledTime
        return FetchDescriptor<WakeRecord>(
            predicate: #Predicate<WakeRecord> { record in
                record.alarmID == targetAlarm && record.scheduledTime == targetTime
            }
        )
    }

    /// Newest first. Equal scheduled times fall back to the id string so the order is stable.
    public static func sortedHistory(_ records: [WakeRecord]) -> [WakeRecord] {
        records.sorted { lhs, rhs in
            if lhs.scheduledTime != rhs.scheduledTime {
                return lhs.scheduledTime > rhs.scheduledTime
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    /// The occurrence this record belongs to.
    public var occurrenceRef: OccurrenceRef {
        OccurrenceRef(alarmID: alarmID, originalFireDate: scheduledTime)
    }
}

import BirdiShared
import Foundation
import Observation
import SwiftData

/// Create, edit, switch on or off, and delete alarms (HOME-01). Every change is saved to SwiftData first
/// and then handed to the scheduler, so what rings always follows what is stored.
///
/// A failed save never crashes: the message lands in `lastSaveError` for the UI to show, and the
/// scheduler still runs against whatever the context holds.
@MainActor
@Observable
final class AlarmLibrary {
    /// The reason the last save failed, or nil when it worked.
    private(set) var lastSaveError: String?

    // Not private: the Skip Next, Undo and I'm Up actions live in AlarmLibrary+Actions.swift.
    @ObservationIgnored let modelContext: ModelContext
    @ObservationIgnored let scheduler: AlarmScheduler

    init(modelContext: ModelContext, scheduler: AlarmScheduler) {
        self.modelContext = modelContext
        self.scheduler = scheduler
    }

    /// Saves a new alarm. The first save is also where Birdi asks for AlarmKit permission (SCHED-07), so
    /// the prompt appears when the user has just made something that needs it.
    @discardableResult
    func create(_ draft: AlarmDraft) async -> WakeAlarm {
        let alarm = WakeAlarm(draft: draft.validated())
        modelContext.insert(alarm)
        save()
        await scheduler.requestAuthorizationIfNeeded()
        await scheduler.resyncAll(reason: .edit)
        return alarm
    }

    /// Applies an edit. Saving any change is a fresh start, so a pending Skip Next is cleared (D-02).
    func update(_ alarm: WakeAlarm, with draft: AlarmDraft) async {
        alarm.apply(draft)
        alarm.skippedOccurrence = applyingEdit(alarm.spec).skippedOccurrence
        save()
        await scheduler.resyncAll(reason: .edit)
    }

    /// Switches an alarm on or off from the list. Like an edit, this clears a pending skip.
    func setEnabled(_ alarm: WakeAlarm, _ enabled: Bool) async {
        let updated = settingEnabled(alarm.spec, enabled)
        alarm.isEnabled = updated.isEnabled
        alarm.skippedOccurrence = updated.skippedOccurrence
        save()
        await scheduler.resyncAll(reason: .edit)
    }

    /// Removes an alarm. The resync cancels its AlarmKit alarms because they are no longer desired.
    func delete(_ alarm: WakeAlarm) async {
        modelContext.delete(alarm)
        save()
        await scheduler.resyncAll(reason: .edit)
    }

    func save() {
        do {
            try modelContext.save()
            lastSaveError = nil
        } catch {
            lastSaveError = error.localizedDescription
        }
    }
}

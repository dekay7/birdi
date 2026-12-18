import BirdiShared
import Foundation
import SwiftData

extension AlarmLibrary {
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

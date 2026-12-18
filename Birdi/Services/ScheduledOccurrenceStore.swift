import BirdiShared
import Foundation

/// The per-device record of which AlarmKit alarm stands for which occurrence (SCHED-06).
///
/// It lives in UserDefaults and never syncs: AlarmKit IDs only mean something on the device that
/// scheduled them (DEC-12). The scheduler treats it as the source of truth for what Birdi owns, so a
/// missing or corrupt value reads as "nothing scheduled" and the next resync rebuilds the window and
/// cancels whatever AlarmKit still holds (T-01-19).
struct ScheduledOccurrenceStore {
    static let defaultKey = "birdi.scheduledOccurrences.v1"

    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults, key: String = "birdi.scheduledOccurrences.v1") {
        self.defaults = defaults
        self.key = key
    }

    /// The stored entries, or an empty list when nothing is stored or the bytes cannot be decoded.
    func load() -> [ScheduledOccurrence] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([ScheduledOccurrence].self, from: data)) ?? []
    }

    /// Writes the entries sorted by fire date, then alarm ID, then kind, then AlarmKit ID, so the same set
    /// always produces the same bytes.
    func save(_ entries: [ScheduledOccurrence]) {
        let sorted = entries.sorted(by: Self.order)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(sorted) else { return }
        defaults.set(data, forKey: key)
    }

    private static func order(_ a: ScheduledOccurrence, _ b: ScheduledOccurrence) -> Bool {
        let x = a.occurrence
        let y = b.occurrence
        if x.fireDate != y.fireDate { return x.fireDate < y.fireDate }
        if x.alarmID.uuidString != y.alarmID.uuidString { return x.alarmID.uuidString < y.alarmID.uuidString }
        if x.kind != y.kind { return x.kind.rawValue < y.kind.rawValue }
        return a.alarmKitID.uuidString < b.alarmKitID.uuidString
    }
}

import Foundation

/// One alarm the AlarmKit Lab scheduled and still owns.
struct LabEntry: Codable, Equatable {
    var id: UUID
    /// The sound variant (or "Burst 2 of 5", "Limit probe") the alarm was scheduled for.
    var variant: String
    var scheduledFor: Date
}

/// The AlarmKit IDs the lab owns, kept apart from the scheduler's occurrence store (FND-07, T-01-28, T-01-29).
///
/// The scheduler's `orphanExclusions` returns these IDs so a resync never cancels a lab alarm, and the lab
/// only ever cancels IDs listed here, so neither side can touch the other's alarms. The list lives in
/// UserDefaults, so it survives a relaunch: an alarm scheduled in the lab and still pending when the app
/// is killed can be cancelled the next time the lab opens. Unreadable data reads as empty.
struct LabRegistry {
    static let defaultKey = "birdi.lab.alarmIDs.v1"

    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults, key: String = "birdi.lab.alarmIDs.v1") {
        self.defaults = defaults
        self.key = key
    }

    /// Every lab alarm ID.
    var ids: Set<UUID> {
        Set(all().map(\.id))
    }

    /// The entries, in the order they were added. Missing or corrupt data gives an empty list.
    func all() -> [LabEntry] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([LabEntry].self, from: data)) ?? []
    }

    /// Adds an entry. An entry with the same ID replaces the old one.
    func add(_ entry: LabEntry) {
        var entries = all().filter { $0.id != entry.id }
        entries.append(entry)
        save(entries)
    }

    func remove(_ id: UUID) {
        save(all().filter { $0.id != id })
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }

    private func save(_ entries: [LabEntry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: key)
    }
}

import BirdiCore
import Foundation

/// The Heavy Sleeper records of this device (HS-02, HS-14). Like the scheduled occurrences they live in
/// UserDefaults and never sync.
///
/// Unlike that store, a value that cannot be read is an error and never an empty list: the records say which
/// backups may be cancelled, so "no records" would end a running chain (T-03-16).
struct ChallengeSessionStore {
    static let defaultKey = "birdi.challengeSessions.v1"

    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults, key: String = "birdi.challengeSessions.v1") {
        self.defaults = defaults
        self.key = key
    }

    /// The stored records, or an empty list when nothing is stored. A record that cannot be decoded is
    /// skipped. It throws when the value is not a list at all.
    func load() throws -> [ChallengeSession] {
        guard let value = defaults.object(forKey: key) else { return [] }
        guard let data = value as? Data else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "not data"))
        }
        return try JSONDecoder().decode([LossyRecord].self, from: data).compactMap(\.session)
    }

    /// Writes the records oldest alarm first, ties by alarm id, so the same set produces the same bytes.
    func save(_ sessions: [ChallengeSession]) {
        let sorted = sessions.sorted {
            if $0.alarmTime != $1.alarmTime { return $0.alarmTime < $1.alarmTime }
            return $0.ref.alarmID.uuidString < $1.ref.alarmID.uuidString
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(sorted) else { return }
        defaults.set(data, forKey: key)
    }

    /// Loads, changes one record and saves, without suspending. Records that cannot be read stay untouched.
    func update(_ ref: OccurrenceRef, _ change: (inout ChallengeSession) -> Void) {
        guard var sessions = try? load(), let index = sessions.firstIndex(where: { $0.ref == ref }) else { return }
        change(&sessions[index])
        save(sessions)
    }

    private struct LossyRecord: Decodable {
        let session: ChallengeSession?
        init(from decoder: Decoder) throws {
            session = try? ChallengeSession(from: decoder)
        }
    }
}

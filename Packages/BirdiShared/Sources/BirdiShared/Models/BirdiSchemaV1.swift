import Foundation
import SwiftData

/// Version 1 of the Birdi SwiftData schema (DATA-04).
///
/// Both models are nested here so a later `BirdiSchemaV2` can declare its own classes with the
/// same names. Everything in this schema is CloudKit-safe (CON-05): a default on every stored
/// property, no uniqueness attribute and no relationships.
///
/// The three config structs on `WakeAlarm` and the challenge type on `WakeRecord` are stored as
/// JSON `Data` or a raw string, not as SwiftData composite attributes. That keeps the tolerant
/// decoders from plan 01-04 in the read path, so adding a config field later never needs a
/// schema migration, and a corrupt blob reads back as the default config (T-01-11).
public enum BirdiSchemaV1: VersionedSchema {
    public static let versionIdentifier = Schema.Version(1, 0, 0)

    public static var models: [any PersistentModel.Type] {
        [WakeAlarm.self, WakeRecord.self]
    }

    /// One alarm the user configured (DATA-01).
    @Model
    public final class WakeAlarm {
        public var id: UUID = UUID()
        public var label: String = ""
        /// Local wall-clock hour, 0...23.
        public var hour: Int = 7
        /// Local wall-clock minute, 0...59.
        public var minute: Int = 0
        /// 1 = Sunday ... 7 = Saturday. Empty means a one-time alarm.
        public var repeatDays: [Int] = []
        public var isEnabled: Bool = true
        /// Fire date of the skipped occurrence. Clearing it once it passes is the caller's rule.
        public var skippedOccurrence: Date? = nil

        /// JSON for `SunriseConfig`. Empty or undecodable data reads as the default config.
        public var sunriseData: Data = Data()
        /// JSON for `AudioConfig`. Empty or undecodable data reads as the default config.
        public var audioData: Data = Data()
        /// JSON for `HeavySleeperConfig`. Empty or undecodable data reads as the default config.
        public var heavySleeperData: Data = Data()

        public var wakeUpCheckEnabled: Bool = false
        public var wakeUpCheckDelayMinutes: Int = 5

        public var sunrise: SunriseConfig {
            get { decodeConfig(sunriseData, fallback: SunriseConfig()) }
            set { sunriseData = encodeConfig(newValue) }
        }

        public var audio: AudioConfig {
            get { decodeConfig(audioData, fallback: AudioConfig()) }
            set { audioData = encodeConfig(newValue) }
        }

        public var heavySleeper: HeavySleeperConfig {
            get { decodeConfig(heavySleeperData, fallback: HeavySleeperConfig()) }
            set { heavySleeperData = encodeConfig(newValue) }
        }

        public init(
            id: UUID = UUID(),
            label: String = "",
            hour: Int = 7,
            minute: Int = 0,
            repeatDays: [Int] = [],
            isEnabled: Bool = true
        ) {
            self.id = id
            self.label = label
            self.hour = hour
            self.minute = minute
            self.repeatDays = repeatDays
            self.isEnabled = isEnabled
        }
    }

    /// One recorded wake-up (DATA-02). Callers upsert by `WakeRecord.matching`; the store itself
    /// never merges rows.
    @Model
    public final class WakeRecord {
        public var id: UUID = UUID()
        public var alarmID: UUID = UUID()
        /// Fixed epoch defaults keep launch time out of the schema.
        public var scheduledTime: Date = Date(timeIntervalSince1970: 0)
        public var dismissedTime: Date = Date(timeIntervalSince1970: 0)
        public var dismissedEarly: Bool = false
        /// Raw value of `ChallengeType`. `nil` means no challenge was completed.
        public var challengeCompletedRaw: String? = nil
        /// Heavy Sleeper: the 30 minute cap was hit without completing the challenge.
        public var backupChainExhausted: Bool = false
        /// `nil` means the Wake-Up Check was not enabled, which differs from `false` (failed).
        public var wakeUpCheckPassed: Bool? = nil
        public var briefingShown: Bool = false

        public var challengeCompleted: ChallengeType? {
            get {
                guard let raw = challengeCompletedRaw else { return nil }
                // A stored value this build does not know maps to .shake, like the decoder does.
                return ChallengeType(rawValue: raw) ?? .shake
            }
            set { challengeCompletedRaw = newValue?.rawValue }
        }

        public init(
            alarmID: UUID,
            scheduledTime: Date,
            dismissedTime: Date = Date.now,
            dismissedEarly: Bool = false,
            challengeCompleted: ChallengeType? = nil
        ) {
            self.id = UUID()
            self.alarmID = alarmID
            self.scheduledTime = scheduledTime
            self.dismissedTime = dismissedTime
            self.dismissedEarly = dismissedEarly
            self.challengeCompletedRaw = challengeCompleted?.rawValue
        }
    }
}

public typealias WakeAlarm = BirdiSchemaV1.WakeAlarm
public typealias WakeRecord = BirdiSchemaV1.WakeRecord

/// Lists the schema versions Birdi has shipped. V1 is the first, so there are no stages yet.
public enum BirdiMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [BirdiSchemaV1.self]
    }

    public static var stages: [MigrationStage] {
        []
    }
}

/// Decodes a stored config blob. Empty or undecodable data returns the fallback, never throws.
private func decodeConfig<T: Decodable>(_ data: Data, fallback: @autoclosure () -> T) -> T {
    guard !data.isEmpty, let value = try? JSONDecoder().decode(T.self, from: data) else {
        return fallback()
    }
    return value
}

/// Encodes a config with sorted keys so equal values always produce equal bytes.
private func encodeConfig<T: Encodable>(_ value: T) -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return (try? encoder.encode(value)) ?? Data()
}

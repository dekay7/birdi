import Foundation

// Embedded configs stored inside a WakeAlarm (DATA-03).
//
// Every decoder reads each key with `decodeIfPresent` and falls back to the property default,
// so alarms stored by an older build still load after a field is added, and a stray unknown key
// is ignored. Nothing here throws on a missing field.

/// Heavy Sleeper challenge kinds. An unknown or malformed stored value decodes as `.shake`.
public enum ChallengeType: String, Codable, CaseIterable, Sendable {
    case shake
    case tap
    case mantra
    case photoHunt

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try? container.decode(String.self)
        self = raw.flatMap(ChallengeType.init(rawValue:)) ?? .shake
    }
}

public struct SunriseConfig: Codable, Hashable, Sendable {
    /// Sunrise durations the editor offers, in minutes.
    public static let durationOptions = [10, 15, 20, 30]

    public var isEnabled: Bool
    public var durationMinutes: Int
    /// Only takes effect in Bedside Mode.
    public var useScreenSunrise: Bool
    /// Intent flag (survives a sanitized .birdi export).
    public var homeKitConfigured: Bool
    public var homeKitAccessoryIDs: [UUID]
    public var requireAtHome: Bool

    public init(
        isEnabled: Bool = true,
        durationMinutes: Int = 20,
        useScreenSunrise: Bool = true,
        homeKitConfigured: Bool = false,
        homeKitAccessoryIDs: [UUID] = [],
        requireAtHome: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.durationMinutes = durationMinutes
        self.useScreenSunrise = useScreenSunrise
        self.homeKitConfigured = homeKitConfigured
        self.homeKitAccessoryIDs = homeKitAccessoryIDs
        self.requireAtHome = requireAtHome
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, durationMinutes, useScreenSunrise, homeKitConfigured, homeKitAccessoryIDs, requireAtHome
    }

    public init(from decoder: Decoder) throws {
        let defaults = SunriseConfig()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? defaults.isEnabled
        durationMinutes = try c.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? defaults.durationMinutes
        useScreenSunrise = try c.decodeIfPresent(Bool.self, forKey: .useScreenSunrise) ?? defaults.useScreenSunrise
        homeKitConfigured = try c.decodeIfPresent(Bool.self, forKey: .homeKitConfigured) ?? defaults.homeKitConfigured
        homeKitAccessoryIDs =
            try c.decodeIfPresent([UUID].self, forKey: .homeKitAccessoryIDs) ?? defaults.homeKitAccessoryIDs
        requireAtHome = try c.decodeIfPresent(Bool.self, forKey: .requireAtHome) ?? defaults.requireAtHome
    }
}

public struct AudioConfig: Codable, Hashable, Sendable {
    /// Bedside Mode only. `nil` means no pre-alarm sound.
    public var preAlarmSoundID: String?
    /// Sound id from sounds.json, played by AlarmKit.
    public var primaryAlarmSoundID: String
    /// 0.0...1.0
    public var preAlarmMaxVolume: Float

    public init(
        preAlarmSoundID: String? = "gentle_birds",
        primaryAlarmSoundID: String = "crisp_chime",
        preAlarmMaxVolume: Float = 0.4
    ) {
        self.preAlarmSoundID = preAlarmSoundID
        self.primaryAlarmSoundID = primaryAlarmSoundID
        self.preAlarmMaxVolume = preAlarmMaxVolume
    }

    private enum CodingKeys: String, CodingKey {
        case preAlarmSoundID, primaryAlarmSoundID, preAlarmMaxVolume
    }

    public init(from decoder: Decoder) throws {
        let defaults = AudioConfig()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Absent key means "use the default"; an explicit null means "no pre-alarm sound".
        if c.contains(.preAlarmSoundID) {
            preAlarmSoundID = try c.decodeIfPresent(String.self, forKey: .preAlarmSoundID)
        } else {
            preAlarmSoundID = defaults.preAlarmSoundID
        }
        primaryAlarmSoundID =
            try c.decodeIfPresent(String.self, forKey: .primaryAlarmSoundID) ?? defaults.primaryAlarmSoundID
        preAlarmMaxVolume = try c.decodeIfPresent(Float.self, forKey: .preAlarmMaxVolume) ?? defaults.preAlarmMaxVolume
    }

    /// The synthesized encoder would omit a nil `preAlarmSoundID`, and the decoder would then read the
    /// absent key as "gentle_birds". Writing an explicit null keeps "no pre-alarm sound" across a round trip.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(preAlarmSoundID, forKey: .preAlarmSoundID)
        try c.encode(primaryAlarmSoundID, forKey: .primaryAlarmSoundID)
        try c.encode(preAlarmMaxVolume, forKey: .preAlarmMaxVolume)
    }
}

public struct HeavySleeperConfig: Codable, Hashable, Sendable {
    public static let countOptions: [Int] = []
    public static let defaultPhrase = ""
    public static let maxPhraseLength = 0
    public static let minPhraseWords = 0

    public static func nearestCount(_ value: Int) -> Int { value }
    public static func wordCount(_ phrase: String) -> Int { 0 }
    public func normalized() -> HeavySleeperConfig { self }

    public var isEnabled: Bool
    public var challengeType: ChallengeType
    /// Default 50 for .shake and .tap.
    public var targetCount: Int
    /// Optional difficulty toggle for .tap.
    public var movingTapTarget: Bool
    public var mantraPhrase: String
    /// Must map to Vision classifier labels.
    public var photoTargetObjects: [String]
    /// Advanced toggle: PhotosPicker plus EXIF check instead of the live camera.
    public var usePrivacyPhotoPicker: Bool

    public init(
        isEnabled: Bool = false,
        challengeType: ChallengeType = .shake,
        targetCount: Int = 50,
        movingTapTarget: Bool = false,
        mantraPhrase: String = "I am awake and ready for the day",
        photoTargetObjects: [String] = ["coffee mug", "toothbrush", "shoe", "chair", "sink"],
        usePrivacyPhotoPicker: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.challengeType = challengeType
        self.targetCount = targetCount
        self.movingTapTarget = movingTapTarget
        self.mantraPhrase = mantraPhrase
        self.photoTargetObjects = photoTargetObjects
        self.usePrivacyPhotoPicker = usePrivacyPhotoPicker
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, challengeType, targetCount, movingTapTarget, mantraPhrase, photoTargetObjects
        case usePrivacyPhotoPicker
    }

    public init(from decoder: Decoder) throws {
        let defaults = HeavySleeperConfig()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? defaults.isEnabled
        challengeType = try c.decodeIfPresent(ChallengeType.self, forKey: .challengeType) ?? defaults.challengeType
        targetCount = try c.decodeIfPresent(Int.self, forKey: .targetCount) ?? defaults.targetCount
        movingTapTarget = try c.decodeIfPresent(Bool.self, forKey: .movingTapTarget) ?? defaults.movingTapTarget
        mantraPhrase = try c.decodeIfPresent(String.self, forKey: .mantraPhrase) ?? defaults.mantraPhrase
        photoTargetObjects =
            try c.decodeIfPresent([String].self, forKey: .photoTargetObjects) ?? defaults.photoTargetObjects
        usePrivacyPhotoPicker =
            try c.decodeIfPresent(Bool.self, forKey: .usePrivacyPhotoPicker) ?? defaults.usePrivacyPhotoPicker
    }
}

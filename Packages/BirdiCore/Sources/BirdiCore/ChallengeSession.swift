import Foundation

// The stored record of one Heavy Sleeper occurrence and every rule on it (HS-02, HS-08, HS-10, HS-14).
//
// After a force-quit nothing Birdi remembers can be trusted, so the screen, the lock, the 30 minute end and
// the Wake-Up Check all follow from this record and the moment the caller passes. Nothing here reads a clock.

/// Why the challenge on screen is not the one the alarm asked for.
public enum ChallengeSwitchReason: String, Codable, Sendable {
    case escapeHatch
    case camera
    case microphone
    case speechModel
    case speechUnsupported
    case noAccelerometer
}

public struct ChallengeSession: Codable, Equatable, Sendable, Identifiable {
    /// Ringing always ends this long after the alarm time (D-04).
    public static let ringWindow: TimeInterval = 1800
    public static let mantraRepeats = 3

    public var ref: OccurrenceRef
    public var label: String
    public var config: HeavySleeperConfig
    public var photoObjectID: String
    public var tapSeed: UInt64
    public var type: ChallengeType
    public var progress: Int
    public var isTapFixed: Bool
    public var switchReason: ChallengeSwitchReason?
    public var lastProgressAt: Date?
    public var completedAt: Date?
    public var completedType: ChallengeType?
    public var exhaustedAt: Date?
    public var earlyOpenedAt: Date?
    /// A Wake-Up Check alarm for this time is scheduled, or was when its time came. `ChallengeSessions.matched`
    /// clears it when the check alarm is gone before its time, and the caller clears it when the user answers.
    public var checkAt: Date?
    /// When the round for `checkAt` was started, so that starting it twice keeps the progress made in it.
    public var checkRoundStartedAt: Date?
    public var cancelledSlots: [Date]

    public init(
        ref: OccurrenceRef,
        label: String = "",
        config: HeavySleeperConfig = HeavySleeperConfig(),
        photoObjectID: String = PhotoObjectCatalog.defaultIDs[0],
        tapSeed: UInt64 = 0,
        checkAt: Date? = nil
    ) {
        self.ref = ref
        self.label = label
        self.config = config.normalized()
        self.photoObjectID = photoObjectID
        self.tapSeed = tapSeed
        self.type = config.challengeType
        self.progress = 0
        self.isTapFixed = false
        self.checkAt = checkAt
        self.cancelledSlots = []
    }

    public var id: OccurrenceRef { ref }
    public var alarmTime: Date { ref.originalFireDate }
    public var deadline: Date { alarmTime.addingTimeInterval(ChallengeSession.ringWindow) }

    /// What `progress` has to reach for the type on screen.
    public var target: Int {
        switch type {
        case .shake, .tap: config.targetCount
        case .mantra: ChallengeSession.mantraRepeats
        case .photoHunt: 1
        }
    }

    private enum CodingKeys: String, CodingKey {
        case ref, label, config, photoObjectID, tapSeed, type, progress, isTapFixed, switchReason
        case lastProgressAt, completedAt, completedType, exhaustedAt, earlyOpenedAt, checkAt
        case checkRoundStartedAt, cancelledSlots
    }

    /// Only `ref` is required: without it a record means nothing. Everything else has a default.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            ref: try c.decode(OccurrenceRef.self, forKey: .ref),
            label: try c.decodeIfPresent(String.self, forKey: .label) ?? "",
            config: try c.decodeIfPresent(HeavySleeperConfig.self, forKey: .config) ?? HeavySleeperConfig()
        )
        photoObjectID = try c.decodeIfPresent(String.self, forKey: .photoObjectID) ?? photoObjectID
        tapSeed = try c.decodeIfPresent(UInt64.self, forKey: .tapSeed) ?? 0
        type = try c.decodeIfPresent(ChallengeType.self, forKey: .type) ?? type
        progress = try c.decodeIfPresent(Int.self, forKey: .progress) ?? 0
        isTapFixed = try c.decodeIfPresent(Bool.self, forKey: .isTapFixed) ?? false
        // A reason from a newer build reads as none.
        switchReason = try c.decodeIfPresent(String.self, forKey: .switchReason)
            .flatMap(ChallengeSwitchReason.init(rawValue:))
        lastProgressAt = try c.decodeIfPresent(Date.self, forKey: .lastProgressAt)
        completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt)
        completedType = try c.decodeIfPresent(ChallengeType.self, forKey: .completedType)
        exhaustedAt = try c.decodeIfPresent(Date.self, forKey: .exhaustedAt)
        earlyOpenedAt = try c.decodeIfPresent(Date.self, forKey: .earlyOpenedAt)
        checkAt = try c.decodeIfPresent(Date.self, forKey: .checkAt)
        checkRoundStartedAt = try c.decodeIfPresent(Date.self, forKey: .checkRoundStartedAt)
        cancelledSlots = try c.decodeIfPresent([Date].self, forKey: .cancelledSlots) ?? []
    }

    /// Whether this challenge is unfinished at `now`.
    public func isActive(now: Date) -> Bool {
        false
    }
}

public enum ChallengeSessions {
    public static func active(
        _ sessions: [ChallengeSession], now: Date, showing: OccurrenceRef?
    ) -> ChallengeSession? {
        nil
    }

    public static func isLocked(alarmID: UUID, in sessions: [ChallengeSession], now: Date) -> Bool {
        false
    }

    public static func nextMoment(_ sessions: [ChallengeSession], now: Date) -> Date? {
        nil
    }
}

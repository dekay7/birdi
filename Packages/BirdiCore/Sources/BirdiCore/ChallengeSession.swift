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

    /// Whether this challenge is unfinished at `now`: from the alarm time up to, not at, the deadline, and
    /// either never completed or completed before a Wake-Up Check that has rung since (HS-12).
    public func isActive(now: Date) -> Bool {
        guard alarmTime <= now, now < deadline else { return false }
        guard let completedAt else { return true }
        guard let checkAt else { return false }
        return checkAt <= now && completedAt < checkAt
    }

    /// True from the deadline on while the last round is unfinished and nothing has recorded that yet (HS-10).
    public func isExhausted(now: Date) -> Bool {
        guard exhaustedAt == nil, now >= deadline else { return false }
        guard let completedAt else { return true }
        guard let checkAt else { return false }
        return checkAt < deadline && completedAt < checkAt
    }

    /// A Wake-Up Check that rings unanswered asks for the alarm's own challenge again, from 0, until 30 minutes
    /// after the original alarm (D-18, HS-12). `completedAt` stays: being older than `checkAt` is what keeps
    /// the session active.
    public mutating func startCheckRoundIfNeeded(now: Date) {
        guard let checkAt, let completedAt, completedAt < checkAt, checkAt <= now, now < deadline else { return }
        if let checkRoundStartedAt, checkRoundStartedAt >= checkAt { return }
        checkRoundStartedAt = now
        type = config.challengeType
        progress = 0
        isTapFixed = false
        switchReason = nil
        lastProgressAt = nil
        cancelledSlots = []
    }

    /// Counts `adding` towards the target and returns true when it is reached. Nothing counts from the
    /// deadline on. Attempts before the alarm time count, which is the early challenge.
    @discardableResult
    public mutating func attempt(adding: Int, now: Date) -> Bool {
        guard now < deadline else { return false }
        startCheckRoundIfNeeded(now: now)
        progress = min(target, progress + max(0, adding))
        lastProgressAt = now
        return progress >= target
    }

    /// Something that shows the user is busy without counting: speech heard, or a photo that was not
    /// recognized (D-03).
    public mutating func noteProgress(now: Date) {
        lastProgressAt = now
    }

    /// Falls back to Tap with the alarm's own count, from 0 (D-07). A moving Tap keeps its count and only
    /// stops moving.
    public mutating func switchToTap(_ reason: ChallengeSwitchReason) {
        if type != .tap {
            type = .tap
            progress = 0
        }
        isTapFixed = true
        switchReason = reason
    }

    public mutating func complete(now: Date) {
        guard now < deadline else { return }
        completedAt = now
        completedType = type
    }

    /// The order every list of sessions uses: oldest alarm first, ties by alarm id.
    static func isOrderedBefore(_ a: ChallengeSession, _ b: ChallengeSession) -> Bool {
        if a.alarmTime != b.alarmTime { return a.alarmTime < b.alarmTime }
        return a.ref.alarmID.uuidString < b.ref.alarmID.uuidString
    }
}

/// One Heavy Sleeper occurrence as the caller knows it from the alarms and the schedule.
public struct HeavyOccurrence: Sendable, Equatable {
    public var ref: OccurrenceRef
    public var label: String
    public var config: HeavySleeperConfig
    public var checkAt: Date?

    public init(ref: OccurrenceRef, label: String, config: HeavySleeperConfig, checkAt: Date? = nil) {
        self.ref = ref
        self.label = label
        self.config = config
        self.checkAt = checkAt
    }
}

public enum ChallengeSessions {
    /// How long a record is kept after its deadline.
    private static let retention: TimeInterval = 2 * 86_400

    /// The sessions that reached their deadline unfinished and have not been marked, oldest first, each marked
    /// with the deadline as its time however late this runs. The caller stores them.
    public static func newlyExhausted(_ sessions: [ChallengeSession], now: Date) -> [ChallengeSession] {
        sessions
            .filter { $0.isExhausted(now: now) }
            .sorted(by: ChallengeSession.isOrderedBefore)
            .map { session in
                var marked = session
                marked.exhaustedAt = session.deadline
                return marked
            }
    }

    /// The stored sessions brought in step with the alarms.
    ///
    /// `upcoming` are the Heavy Sleeper occurrences still ahead. `ringingRefs` are those that are ringing now,
    /// or are inside their 30 minutes and still have live alarms in AlarmKit. A name in `ringingRefs` counts
    /// more than the clock: an alarm can start to ring just after the caller took `now`. It also rebuilds a
    /// lost record, so that there is a challenge to finish. "Heavy" means how the alarm was scheduled when it
    /// rang, not how it is saved now: the caller names an occurrence without a record only if a live alarm of
    /// it was scheduled with the challenge.
    public static func synced<G: RandomNumberGenerator>(
        existing: [ChallengeSession], upcoming: [HeavyOccurrence], ringingRefs: [HeavyOccurrence], now: Date,
        using generator: inout G
    ) -> [ChallengeSession] {
        let next = Dictionary(upcoming.map { ($0.ref, $0) }, uniquingKeysWith: { first, _ in first })
        let ringing = Dictionary(ringingRefs.map { ($0.ref, $0) }, uniquingKeysWith: { first, _ in first })
        func isStale(_ ref: OccurrenceRef) -> Bool {
            now > ref.originalFireDate.addingTimeInterval(ChallengeSession.ringWindow + retention)
        }

        var seen = Set<OccurrenceRef>()
        var result: [ChallengeSession] = []
        for var session in existing where !isStale(session.ref) && seen.insert(session.ref).inserted {
            let entry = next[session.ref]
            let rang = session.alarmTime <= now || ringing[session.ref] != nil
            if !rang {
                if let entry {
                    apply(entry, to: &session, using: &generator)
                } else if session.completedAt == nil {
                    continue
                }
            }
            let checkHasRung = session.checkAt.map { $0 <= now } ?? false
            if session.completedAt == nil, !checkHasRung {
                if !rang, let entry {
                    session.checkAt = entry.checkAt
                } else if let checkAt = entry?.checkAt ?? ringing[session.ref]?.checkAt {
                    session.checkAt = checkAt
                }
            }
            result.append(session)
        }

        for entry in ringingRefs + upcoming where !isStale(entry.ref) && seen.insert(entry.ref).inserted {
            let config = entry.config.normalized()
            let object = PhotoObjectCatalog.pick(from: config.photoTargetObjects, using: &generator)
            result.append(
                ChallengeSession(
                    ref: entry.ref, label: entry.label, config: config, photoObjectID: object.id,
                    tapSeed: generator.next(), checkAt: entry.checkAt))
        }
        return result.sorted(by: ChallengeSession.isOrderedBefore)
    }

    /// Takes an edit of an alarm that has not rung. The object is picked again only when it left the list, and
    /// progress starts over only when the challenge type was changed.
    private static func apply<G: RandomNumberGenerator>(
        _ entry: HeavyOccurrence, to session: inout ChallengeSession, using generator: inout G
    ) {
        let config = entry.config.normalized()
        if config.challengeType != session.config.challengeType {
            session.type = config.challengeType
            session.progress = 0
            session.isTapFixed = false
            session.switchReason = nil
        }
        session.label = entry.label
        session.config = config
        if !config.photoTargetObjects.contains(session.photoObjectID) {
            session.photoObjectID = PhotoObjectCatalog.pick(from: config.photoTargetObjects, using: &generator).id
        }
    }

    /// The only rule for "will this ring on this device". `scheduled` holds what rings or will ring here; the
    /// caller must not pass backups it has not decided to keep, or a deleted alarm would live on through them.
    /// Before its alarm time an unfinished record needs its primary or a backup, and a check that is still
    /// ahead needs its alarm. `canRing` false means Birdi may not ring alarms at all, so nothing stays
    /// unfinished. A record whose alarm time has passed is otherwise never removed.
    public static func matched(
        _ sessions: [ChallengeSession], to scheduled: [Occurrence], canRing: Bool, now: Date
    ) -> [ChallengeSession] {
        let alarms = Set(scheduled.filter { $0.kind != .wakeUpCheck }.map(\.ref))
        let checks = Set(scheduled.filter { $0.kind == .wakeUpCheck }.map(\.ref))
        return sessions.compactMap { session in
            var result = session
            guard canRing else {
                result.checkAt = nil
                return result.completedAt == nil ? nil : result
            }
            if let checkAt = result.checkAt, checkAt > now, !checks.contains(result.ref) {
                result.checkAt = nil
            }
            if result.alarmTime > now, result.completedAt == nil, !alarms.contains(result.ref) { return nil }
            return result
        }
    }

    /// The challenge to show: the one on screen while it is active, otherwise the earliest active one.
    public static func active(
        _ sessions: [ChallengeSession], now: Date, showing: OccurrenceRef?
    ) -> ChallengeSession? {
        let active = sessions.filter { $0.isActive(now: now) }
        return active.first { $0.ref == showing } ?? active.min(by: ChallengeSession.isOrderedBefore)
    }

    /// An alarm cannot be changed while it has an unfinished challenge (D-05).
    public static func isLocked(alarmID: UUID, in sessions: [ChallengeSession], now: Date) -> Bool {
        sessions.contains { $0.ref.alarmID == alarmID && $0.isActive(now: now) }
    }

    /// The next moment at which the answers above can change, for a timer.
    public static func nextMoment(_ sessions: [ChallengeSession], now: Date) -> Date? {
        sessions
            .flatMap { [$0.alarmTime, $0.checkAt, $0.deadline].compactMap { $0 } }
            .filter { $0 > now }
            .min()
    }
}

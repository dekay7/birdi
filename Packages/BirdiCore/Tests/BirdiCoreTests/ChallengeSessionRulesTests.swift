import Foundation
import Testing
@testable import BirdiCore

// Attempts, switching, expiry and keeping records in step (HS-08, HS-10, HS-11, HS-12, HS-14).
// The alarm rings at 07:00 in New York and its Wake-Up Check rings at 07:06.

private let ny = makeCalendar("America/New_York")
private let idA = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
private let idB = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

private func at(_ hour: Int, _ minute: Int, _ second: Int = 0, day: Int = 22) -> Date {
    makeDate(ny, 2026, 12, day, hour, minute, second)
}

private func ref(_ alarm: UUID = idA, _ ring: Date = at(7, 0)) -> OccurrenceRef {
    OccurrenceRef(alarmID: alarm, originalFireDate: ring)
}

private func config(
    _ type: ChallengeType = .shake, count: Int = 50, moving: Bool = false, objects: [String] = ["mug", "shoe"]
) -> HeavySleeperConfig {
    HeavySleeperConfig(
        isEnabled: true, challengeType: type, targetCount: count, movingTapTarget: moving, photoTargetObjects: objects)
}

private func session(
    _ alarm: UUID = idA, _ config: HeavySleeperConfig = config(), at ring: Date = at(7, 0), check: Date? = nil,
    completed: Date? = nil
) -> ChallengeSession {
    var session = ChallengeSession(ref: ref(alarm, ring), config: config, checkAt: check)
    session.completedAt = completed
    return session
}

private func session(
    _ config: HeavySleeperConfig, check: Date? = nil, completed: Date? = nil
) -> ChallengeSession {
    session(idA, config, check: check, completed: completed)
}

private func heavy(
    _ config: HeavySleeperConfig, label: String = "Work", check: Date? = nil
) -> HeavyOccurrence {
    heavy(idA, config, label: label, check: check)
}

private func heavy(
    _ alarm: UUID = idA, _ config: HeavySleeperConfig = config(), at ring: Date = at(7, 0), label: String = "Work",
    check: Date? = nil
) -> HeavyOccurrence {
    HeavyOccurrence(ref: ref(alarm, ring), label: label, config: config, checkAt: check)
}

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64 = 7

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// `synced`, run twice on its own output, which must not change anything.
private func synced(
    _ existing: [ChallengeSession], upcoming: [HeavyOccurrence] = [], ringing: [HeavyOccurrence] = [], now: Date
) -> [ChallengeSession] {
    var generator = SeededGenerator()
    let once = ChallengeSessions.synced(
        existing: existing, upcoming: upcoming, ringingRefs: ringing, now: now, using: &generator)
    let twice = ChallengeSessions.synced(
        existing: once, upcoming: upcoming, ringingRefs: ringing, now: now, using: &generator)
    #expect(once == twice)
    return once
}

/// `matched`, run twice on its own output, which must not change anything.
private func matched(
    _ sessions: [ChallengeSession], _ scheduled: [Occurrence], canRing: Bool = true, now: Date
) -> [ChallengeSession] {
    let once = ChallengeSessions.matched(sessions, to: scheduled, canRing: canRing, now: now)
    #expect(ChallengeSessions.matched(once, to: scheduled, canRing: canRing, now: now) == once)
    return once
}

private func primary(_ alarm: UUID = idA, _ ring: Date = at(7, 0)) -> Occurrence {
    Occurrence(alarmID: alarm, fireDate: ring, kind: .primary, originalFireDate: ring)
}

private func check(_ alarm: UUID = idA, _ ring: Date = at(7, 0), at time: Date = at(7, 6)) -> Occurrence {
    Occurrence(alarmID: alarm, fireDate: time, kind: .wakeUpCheck, originalFireDate: ring)
}

@Suite("Heavy Sleeper session: attempts, switching, completing")
struct ChallengeSessionProgressTests {
    @Test func theTargetDependsOnTheTypeOnScreen() {
        #expect(session(config(.shake, count: 100)).target == 100)
        #expect(session(config(.tap, count: 25)).target == 25)
        #expect(session(config(.mantra, count: 100)).target == 3)
        #expect(session(config(.photoHunt, count: 100)).target == 1)
    }

    @Test func theLastAttemptBeforeTheDeadlineReachesTheTarget() {
        var s = session()
        s.progress = 49
        let reached1 = s.attempt(adding: 1, now: at(7, 29, 59))
        #expect(reached1)
        #expect(s.progress == 50)
        #expect(s.lastProgressAt == at(7, 29, 59))
    }

    @Test func anAttemptAtTheDeadlineChangesNothing() {
        var s = session()
        s.progress = 49
        let before = s
        let reached2 = s.attempt(adding: 1, now: at(7, 30))
        #expect(!reached2)
        #expect(s == before)
        s.complete(now: at(7, 30))
        #expect(s == before)
        #expect(s.isExhausted(now: at(7, 30)))
    }

    @Test func progressNeverGoesDownOrPastTheTarget() {
        var s = session()
        let reached3 = s.attempt(adding: 10, now: at(7, 1))
        #expect(!reached3)
        let reached4 = s.attempt(adding: -5, now: at(7, 2))
        #expect(!reached4)
        #expect(s.progress == 10)
        let reached5 = s.attempt(adding: 100, now: at(7, 3))
        #expect(reached5)
        #expect(s.progress == 50)
    }

    @Test func noteProgressSetsOnlyTheTime() {
        var s = session()
        s.noteProgress(now: at(7, 2))
        var expected = session()
        expected.lastProgressAt = at(7, 2)
        #expect(s == expected)
    }

    @Test func switchingToTapStartsAtZeroWithTheAlarmsOwnCount() {
        var s = session(config(.shake, count: 100))
        s.progress = 30
        s.switchToTap(.noAccelerometer)
        #expect(s.type == .tap)
        #expect(s.progress == 0)
        #expect(s.target == 100)
        #expect(s.isTapFixed)
        #expect(s.switchReason == .noAccelerometer)

        var mantra = session(config(.mantra, count: 25))
        mantra.progress = 2
        mantra.switchToTap(.microphone)
        #expect(mantra.progress == 0)
        #expect(mantra.target == 25)
    }

    @Test func theHatchOnAMovingTapOnlyStopsTheButton() {
        var s = session(config(.tap, moving: true))
        s.progress = 30
        #expect(!s.isTapFixed)
        s.switchToTap(.escapeHatch)
        #expect(s.progress == 30)
        #expect(s.isTapFixed)
        #expect(s.switchReason == .escapeHatch)
    }

    @Test func completingRecordsTheTypeThatWasOnScreen() {
        var s = session(config(.mantra))
        s.switchToTap(.escapeHatch)
        s.complete(now: at(7, 3))
        #expect(s.completedAt == at(7, 3))
        #expect(s.completedType == .tap)
    }

    @Test func theCheckRoundStartsAgainFromZeroOnce() {
        var s = session(config(.mantra, count: 25), check: at(7, 6))
        s.switchToTap(.microphone)
        s.attempt(adding: 25, now: at(7, 3))
        s.complete(now: at(7, 3))
        s.cancelledSlots = [at(7, 4)]

        var early = s
        early.startCheckRoundIfNeeded(now: at(7, 5, 59))
        #expect(early == s)

        s.startCheckRoundIfNeeded(now: at(7, 6))
        #expect(s.progress == 0)
        #expect(s.type == .mantra)
        #expect(s.switchReason == nil)
        #expect(!s.isTapFixed)
        #expect(s.cancelledSlots.isEmpty)
        #expect(s.completedAt == at(7, 3))
        #expect(s.isActive(now: at(7, 6)))

        s.attempt(adding: 1, now: at(7, 7))
        let inRound = s
        s.startCheckRoundIfNeeded(now: at(7, 8))
        #expect(s == inRound)
    }

    @Test func noCheckRoundForAnUnfinishedSessionOrAfterTheDeadline() {
        var unfinished = session(check: at(7, 6))
        unfinished.progress = 20
        unfinished.startCheckRoundIfNeeded(now: at(7, 6))
        #expect(unfinished.progress == 20)

        var late = session(check: at(7, 6), completed: at(7, 3))
        late.progress = 50
        late.startCheckRoundIfNeeded(now: at(7, 30))
        #expect(late.progress == 50)
    }
}

@Suite("Heavy Sleeper session: the 30 minute end (HS-10)")
struct ChallengeSessionExhaustionTests {
    @Test func exhaustedOnlyAtTheDeadlineAndWhileUnfinished() {
        #expect(!session().isExhausted(now: at(7, 29, 59)))
        #expect(session().isExhausted(now: at(7, 30)))
        #expect(!session(completed: at(7, 3)).isExhausted(now: at(7, 30)))
        #expect(session(check: at(7, 6), completed: at(7, 3)).isExhausted(now: at(7, 30)))
        #expect(!session(check: at(7, 6), completed: at(7, 7)).isExhausted(now: at(7, 30)))
        #expect(!session(check: at(7, 31), completed: at(7, 3)).isExhausted(now: at(8, 0)))
        var marked = session()
        marked.exhaustedAt = at(7, 30)
        #expect(!marked.isExhausted(now: at(8, 0)))
    }

    @Test func markedOnceWithTheDeadlineAsItsTimeOldestFirst() {
        let sessions = [session(idB, at: at(7, 10)), session(idB), session(idA)]
        let result = ChallengeSessions.newlyExhausted(sessions, now: at(9, 0))
        #expect(result.map(\.ref) == [ref(idA), ref(idB), ref(idB, at(7, 10))])
        #expect(result.map(\.exhaustedAt) == [at(7, 30), at(7, 30), at(7, 40)])
        #expect(ChallengeSessions.newlyExhausted(result, now: at(10, 0)).isEmpty)
        #expect(ChallengeSessions.newlyExhausted([], now: at(9, 0)).isEmpty)
    }

    @Test func atTheHandOverOneIsExhaustedAndTheNextActive() {
        let first = session(idA)
        let second = session(idB, at: at(7, 30))
        #expect(ChallengeSessions.newlyExhausted([first, second], now: at(7, 30)).map(\.ref) == [ref(idA)])
        #expect(second.isActive(now: at(7, 30)))
    }
}

@Suite("Heavy Sleeper sessions: synced")
struct ChallengeSessionsSyncedTests {
    @Test func aNewUpcomingOccurrenceGetsOneRecordWithOnePickedObject() {
        let result = synced([], upcoming: [heavy(config(.photoHunt, count: 60), check: at(7, 6))], now: at(6, 0))
        #expect(result.count == 1)
        #expect(result.first?.label == "Work")
        #expect(result.first?.config.targetCount == 50)
        #expect(["mug", "shoe"].contains(result.first?.photoObjectID))
        #expect(result.first?.checkAt == at(7, 6))
        #expect(result.first?.type == .photoHunt)
    }

    @Test func anEditBeforeTheRingIsTakenOverAndTheObjectStaysIfItIsStillListed() {
        var old = session(config(.photoHunt, objects: ["mug"]))
        old.photoObjectID = "mug"
        let kept = synced(
            [old], upcoming: [heavy(config(.photoHunt, count: 100, objects: ["mug", "chair"]), label: "New")],
            now: at(6, 0))
        #expect(kept.first?.photoObjectID == "mug")
        #expect(kept.first?.label == "New")
        #expect(kept.first?.config.targetCount == 100)

        let repicked = synced([old], upcoming: [heavy(config(.photoHunt, objects: ["chair"]))], now: at(6, 0))
        #expect(repicked.first?.photoObjectID == "chair")
    }

    @Test func anEarlyChallengeKeepsItsProgressUnlessTheTypeWasEdited() {
        var old = session()
        old.progress = 12
        #expect(synced([old], upcoming: [heavy()], now: at(6, 50)).first?.progress == 12)

        let edited = synced([old], upcoming: [heavy(config(.mantra))], now: at(6, 50)).first
        #expect(edited?.type == .mantra)
        #expect(edited?.progress == 0)
    }

    @Test func aRecordThatIsNoLongerUpcomingAndHasNotRungGoesAway() {
        #expect(synced([session()], now: at(6, 0)).isEmpty)
        #expect(synced([session(completed: at(5, 50))], now: at(6, 0)).count == 1)
        #expect(synced([session()], now: at(7, 0)).count == 1)
    }

    @Test func aRecordThatHasRungKeepsItsConfigAndObject() {
        var old = session(config(.photoHunt, objects: ["mug"]))
        old.photoObjectID = "mug"
        let result = synced(
            [old], upcoming: [heavy(config(.shake, count: 200, objects: ["chair"]), label: "New", check: at(7, 6))],
            now: at(7, 1))
        #expect(result.first?.config == old.config)
        #expect(result.first?.label == "")
        #expect(result.first?.photoObjectID == "mug")
        #expect(result.first?.checkAt == at(7, 6))
    }

    @Test func theCheckTimeIsOnlyUpdatedForAnUnfinishedSessionWhoseCheckHasNotRung() {
        let rung = synced([session(check: at(7, 6))], upcoming: [heavy(check: at(7, 11))], now: at(7, 7))
        #expect(rung.first?.checkAt == at(7, 6))
        let done = synced(
            [session(check: at(7, 6), completed: at(7, 2))], upcoming: [heavy(check: at(7, 11))], now: at(7, 3))
        #expect(done.first?.checkAt == at(7, 6))
        // A ringing entry that knows no check does not erase the stored one.
        let ringing = synced([session(check: at(7, 6))], ringing: [heavy()], now: at(7, 1))
        #expect(ringing.first?.checkAt == at(7, 6))
    }

    @Test func aRingingAlarmWithoutARecordGetsOne() {
        let result = synced([], ringing: [heavy()], now: at(7, 2))
        #expect(result.map(\.ref) == [ref()])
        #expect(result.first?.isActive(now: at(7, 2)) == true)
    }

    @Test func aNameInRingingRefsCountsMoreThanTheClock() {
        let now = at(7, 0).addingTimeInterval(-0.1)
        let record = session()
        #expect(synced([record], ringing: [heavy(label: "New")], now: now) == [record])
        #expect(synced([record], now: now).isEmpty)
    }

    @Test func recordsGoAwayTwoDaysAfterTheirDeadline() {
        let record = session()
        #expect(synced([record], now: at(7, 30, day: 24)).count == 1)
        #expect(synced([record], now: at(7, 30, 1, day: 24)).isEmpty)
        #expect(synced([], ringing: [heavy()], now: at(8, 0, day: 25)).isEmpty)
    }

    @Test func theResultIsOrderedOldestFirstAndRepeatable() {
        let upcoming = [heavy(idB, at: at(7, 10)), heavy(idB), heavy(idA)]
        let first = synced([], upcoming: upcoming, now: at(6, 0))
        #expect(first.map(\.ref) == [ref(idA), ref(idB), ref(idB, at(7, 10))])
        #expect(first == synced([], upcoming: upcoming, now: at(6, 0)))
    }
}

@Suite("Heavy Sleeper sessions: matched to what rings on this phone (HS-14)")
struct ChallengeSessionsMatchedTests {
    @Test func aCheckThatIsGoneBeforeItsTimeNeverStartsARound() {
        for completed in [at(7, 3), at(6, 50)] {
            let record = session(check: at(7, 6), completed: completed)
            let kept = matched([record], [primary(), check()], now: at(7, 4))
            #expect(kept == [record])
            #expect(kept.first?.isActive(now: at(7, 6)) == true)

            let dropped = matched([record], [primary()], now: at(7, 4))
            #expect(dropped.first?.checkAt == nil)
            #expect(dropped.first?.isActive(now: at(7, 6)) == false)

            #expect(matched([record], [], now: at(7, 7)) == [record])
        }
    }

    @Test func aRecordBeforeItsAlarmNeedsItsPrimaryOrABackup() {
        let now = at(22, 0, day: 21)
        #expect(matched([session()], [primary()], now: now) == [session()])
        // A backup is any occurrence of the same ref that is not the check.
        let backup = Occurrence(alarmID: idA, fireDate: at(7, 1), kind: .primary, originalFireDate: at(7, 0))
        #expect(matched([session()], [backup], now: now) == [session()])

        let others = [check(), primary(idA, at(7, 0, day: 23)), primary(idB)]
        let gone = matched([session(check: at(7, 6))], others.filter { $0 != check() }, now: now)
        #expect(gone.isEmpty)
        let checkOnly = matched([session(check: at(7, 6))], [check()], now: now)
        #expect(checkOnly.isEmpty)
        #expect(ChallengeSessions.active(gone, now: at(7, 0), showing: nil) == nil)
        #expect(!ChallengeSessions.isLocked(alarmID: idA, in: gone, now: at(7, 0)))
        #expect(ChallengeSessions.newlyExhausted(gone, now: at(7, 30)).isEmpty)
    }

    @Test func aCompletedRecordStaysWithoutItsAlarm() {
        let done = session(completed: at(6, 50))
        #expect(matched([done], [], now: at(6, 55)) == [done])
    }

    @Test func withoutPermissionToRingNothingIsUnfinished() {
        let sessions = [session(check: at(7, 6)), session(idB, check: at(7, 6), completed: at(7, 2))]
        let result = matched(sessions, [primary(), check()], canRing: false, now: at(7, 3))
        #expect(result.map(\.ref) == [ref(idB)])
        #expect(result.first?.checkAt == nil)
    }

    @Test func aRecordThatHasRungIsNeverRemoved() {
        let record = session()
        #expect(matched([record], [], now: at(7, 0)) == [record])
        #expect(matched([record], [], now: at(9, 0)) == [record])
    }
}

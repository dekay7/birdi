import Foundation
import Testing
@testable import BirdiCore

// The alarm rings at 07:00 in New York and its Wake-Up Check rings at 07:06. Nothing here reads Date().

private let ny = makeCalendar("America/New_York")
private let idA = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
private let idB = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

private func at(_ hour: Int, _ minute: Int, _ second: Int = 0, day: Int = 22) -> Date {
    makeDate(ny, 2026, 12, day, hour, minute, second)
}

private func session(
    _ alarm: UUID = idA, at ring: Date = at(7, 0), type: ChallengeType = .shake, check: Date? = nil,
    completed: Date? = nil
) -> ChallengeSession {
    var session = ChallengeSession(
        ref: OccurrenceRef(alarmID: alarm, originalFireDate: ring),
        config: HeavySleeperConfig(isEnabled: true, challengeType: type),
        checkAt: check
    )
    session.completedAt = completed
    return session
}

@Suite("Heavy Sleeper session: is the challenge unfinished (HS-14)")
struct ChallengeSessionActiveTests {
    @Test func activeFromTheAlarmTimeUntilTheDeadline() {
        let s = session()
        #expect(!s.isActive(now: at(6, 59, 59)))
        #expect(s.isActive(now: at(7, 0)))
        #expect(s.isActive(now: at(7, 29, 59)))
        #expect(!s.isActive(now: at(7, 30)))
    }

    @Test func instantsAreNotRounded() {
        let s = session()
        #expect(!s.isActive(now: at(7, 0).addingTimeInterval(-0.001)))
        #expect(s.isActive(now: at(7, 30).addingTimeInterval(-0.001)))
    }

    @Test func theDeadlineIsExactly1800SecondsAlsoAcrossADSTChange() {
        // New York springs forward at 02:00 on 2027-03-14.
        let ring = makeDate(ny, 2027, 3, 14, 1, 50)
        let s = session(at: ring)
        #expect(s.alarmTime == ring)
        #expect(s.deadline.timeIntervalSince(ring) == 1800)
        #expect(s.isActive(now: ring.addingTimeInterval(1799)))
        #expect(!s.isActive(now: ring.addingTimeInterval(1800)))
    }

    @Test func aCompletedChallengeWithoutACheckIsOver() {
        let s = session(completed: at(7, 3))
        #expect(!s.isActive(now: at(7, 3)))
        #expect(!s.isActive(now: at(7, 10)))
    }

    @Test func anUnansweredCheckMakesItUnfinishedAgainUntilTheOriginalDeadline() {
        let s = session(check: at(7, 6), completed: at(7, 3))
        #expect(!s.isActive(now: at(7, 5)))
        #expect(s.isActive(now: at(7, 6)))
        #expect(!s.isActive(now: at(7, 30)))
    }

    @Test func completingAfterTheCheckRangEndsIt() {
        var s = session(check: at(7, 6))
        #expect(s.isActive(now: at(7, 6)))
        s.completedAt = at(7, 7)
        #expect(!s.isActive(now: at(7, 8)))
    }

    @Test func aChallengeCompletedEarlyComesBackWithTheCheck() {
        let s = session(check: at(7, 6), completed: at(6, 50))
        #expect(!s.isActive(now: at(7, 1)))
        #expect(s.isActive(now: at(7, 6)))
    }

    @Test func theSessionOnScreenStaysWhileItIsActive() {
        let first = session(idB, at: at(7, 0))
        let second = session(idA, at: at(7, 10))
        let both = [second, first]
        #expect(ChallengeSessions.active(both, now: at(7, 15), showing: second.ref)?.ref == second.ref)
        #expect(ChallengeSessions.active(both, now: at(7, 15), showing: nil)?.ref == first.ref)
        // At 07:30 the first one is over, also when it was on screen.
        #expect(ChallengeSessions.active(both, now: at(7, 30), showing: first.ref)?.ref == second.ref)
        #expect(ChallengeSessions.active([], now: at(7, 15), showing: nil) == nil)
    }

    @Test func equalAlarmTimesAreTakenByAlarmID() {
        let both = [session(idB), session(idA)]
        #expect(ChallengeSessions.active(both, now: at(7, 1), showing: nil)?.ref.alarmID == idA)
    }

    @Test func oneDeadlineAtAnotherAlarmTimeHandsOverAtThatInstant() {
        let first = session(idA, at: at(7, 0))
        let second = session(idB, at: at(7, 30))
        #expect(!first.isActive(now: at(7, 30)))
        #expect(ChallengeSessions.active([first, second], now: at(7, 30), showing: first.ref)?.ref == second.ref)
    }

    @Test func onlyTheAlarmWithAnActiveSessionIsLocked() {
        let sessions = [session(idA)]
        #expect(ChallengeSessions.isLocked(alarmID: idA, in: sessions, now: at(7, 0)))
        #expect(!ChallengeSessions.isLocked(alarmID: idB, in: sessions, now: at(7, 0)))
        #expect(!ChallengeSessions.isLocked(alarmID: idA, in: sessions, now: at(6, 59)))
        #expect(!ChallengeSessions.isLocked(alarmID: idA, in: sessions, now: at(7, 30)))
        #expect(!ChallengeSessions.isLocked(alarmID: idA, in: [], now: at(7, 0)))
    }

    @Test func theNextMomentIsTheNearestFutureAlarmCheckOrDeadline() {
        let sessions = [session(check: at(7, 6))]
        #expect(ChallengeSessions.nextMoment(sessions, now: at(6, 0)) == at(7, 0))
        #expect(ChallengeSessions.nextMoment(sessions, now: at(7, 0)) == at(7, 6))
        #expect(ChallengeSessions.nextMoment(sessions, now: at(7, 6)) == at(7, 30))
        #expect(ChallengeSessions.nextMoment(sessions, now: at(7, 30)) == nil)
        #expect(ChallengeSessions.nextMoment([], now: at(7, 0)) == nil)
    }

    @Test func aRecordWithOnlyItsKeyDecodes() throws {
        let json = #"{"ref":{"alarmID":"00000000-0000-0000-0000-00000000000A","originalFireDate":0},"later":true}"#
        let s = try JSONDecoder().decode(ChallengeSession.self, from: Data(json.utf8))
        #expect(s.ref.alarmID == idA)
        #expect(s.type == .shake)
        #expect(s.progress == 0)
        #expect(s.target == 50)
        #expect(s.completedAt == nil)
        #expect(s.cancelledSlots.isEmpty)
    }

    @Test func aRecordSurvivesARoundTripAndAnUnknownSwitchReasonReadsAsNone() throws {
        var s = session(type: .mantra, check: at(7, 6), completed: at(7, 3))
        s.switchReason = .camera
        s.cancelledSlots = [at(7, 1)]
        let data = try JSONEncoder().encode(s)
        #expect(try JSONDecoder().decode(ChallengeSession.self, from: data) == s)

        let text = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "camera", with: "future")
        #expect(try JSONDecoder().decode(ChallengeSession.self, from: Data(text.utf8)).switchReason == nil)
    }
}

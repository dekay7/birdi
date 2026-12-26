import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// No way around the challenge (D-05): what an unfinished one locks, tried through the library, the ring setting
/// and the Wake-Up Check answer. Tuesday's alarm rings at 07:00.
@MainActor
final class ChallengeLockTests: XCTestCase {
    /// The alarm has rung and its challenge is unfinished at 07:05.
    private func locked() async throws -> (ChallengeRig, WakeAlarm) {
        let rig = ChallengeRig()
        let alarm = try await rig.create()
        await rig.pass(to: rig.t(5))
        return (rig, alarm)
    }

    private func finishChallenge(_ rig: ChallengeRig) {
        rig.challenges.startChallenge()
        rig.challenges.attempt(adding: 50)
    }

    private func edited(_ rig: ChallengeRig) -> AlarmDraft {
        var draft = rig.draft()
        draft.label = "Changed"
        return draft
    }

    // MARK: The library

    func testEveryChangeToALockedAlarmIsRefused() async throws {
        let (rig, alarm) = try await locked()
        let entries = rig.services.scheduler.scheduledEntries()
        let cancelled = rig.engine.cancelledIDs
        let library = rig.services.library

        let updated = await library.update(alarm, with: edited(rig))
        let switched = await library.setEnabled(alarm, false)
        let skipped = await library.skipNext(alarm)
        let unskipped = await library.undoSkip(alarm)
        let deleted = await library.delete(alarm)

        XCTAssertEqual([updated, switched, skipped, unskipped, deleted], [false, false, false, false, false])
        XCTAssertEqual(library.refusedAlarmID, alarm.id)
        XCTAssertEqual(alarm.label, "Up")
        XCTAssertNil(alarm.skippedOccurrence)
        XCTAssertEqual(try rig.services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>()).count, 1)
        XCTAssertEqual(rig.services.scheduler.scheduledEntries(), entries)
        XCTAssertEqual(rig.engine.cancelledIDs, cancelled)
    }

    func testAnotherAlarmCanBeChangedDuringAChallenge() async throws {
        let (rig, _) = try await locked()
        var draft = AlarmDraft.newAlarm()
        draft.hour = 9
        let other = await rig.services.library.create(draft)
        draft.label = "Changed"

        let updated = await rig.services.library.update(other, with: draft)
        let deleted = await rig.services.library.delete(other)

        XCTAssertTrue(updated)
        XCTAssertTrue(deleted)
    }

    func testTheLockEndsWhenTheChallengeIsDone() async throws {
        let (rig, alarm) = try await locked()
        finishChallenge(rig)

        let updated = await rig.services.library.update(alarm, with: edited(rig))

        XCTAssertTrue(updated)
        XCTAssertEqual(alarm.label, "Changed")
    }

    func testTheLockEndsAfterThirtyMinutes() async throws {
        let (rig, alarm) = try await locked()
        rig.clock.now = rig.t(30)

        let deleted = await rig.services.library.delete(alarm)

        XCTAssertTrue(deleted)
    }

    func testRecordsThatCannotBeReadDoNotLock() async throws {
        let (rig, alarm) = try await locked()
        rig.defaults.set("damaged", forKey: ChallengeSessionStore.defaultKey)

        let deleted = await rig.services.library.delete(alarm)

        XCTAssertTrue(deleted)
    }

    func testNothingIsLockedWhileBirdiMayNotRingAlarms() async throws {
        let (rig, alarm) = try await locked()
        rig.engine.authorization = .denied

        let switched = await rig.services.library.setEnabled(alarm, false)

        XCTAssertTrue(switched)
    }

    func testExpiredSkipsAreClearedDuringALock() async throws {
        let (rig, alarm) = try await locked()
        alarm.skippedOccurrence = rig.t(-60)

        rig.services.library.clearExpiredSkips()

        XCTAssertNil(alarm.skippedOccurrence)
    }

    func testARecordBeforeItsAlarmTimeDoesNotLock() async throws {
        let rig = ChallengeRig()
        let alarm = try await rig.create()
        rig.clock.now = rig.t(-10)

        let updated = await rig.services.library.update(alarm, with: edited(rig))

        XCTAssertTrue(updated)
    }
}

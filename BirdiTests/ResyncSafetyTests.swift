import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// A resync pass must never act on data it cannot trust (CR-01, WR-02, SCHED-02, SCHED-03, SCHED-06,
/// SCHED-07). A store that did not open, a saved-alarm read that threw and an AlarmKit read that threw all
/// end the pass with nothing cancelled, scheduled, swept or saved, and say why through `scheduler.pause`.
///
/// The fake engine is the spy: `cancelledIDs`, `scheduleCallCount` and `scheduled` show what a pass did.
/// Monday 2026-12-21 12:00 in New York, so the default alarm (7:00 AM, Monday to Friday) has exactly ten
/// occurrences in the 14 day window.
@MainActor
final class ResyncSafetyTests: XCTestCase {
    private struct TestOpenFailure: Error {}

    /// Two launches of the app over one engine and one set of defaults, like two runs of the real app on
    /// one phone: AlarmKit and the per-device store outlive the process, the in-memory model store does not.
    @MainActor
    private struct LaunchRig {
        let engine = FakeAlarmEngine(authorization: .authorized)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let calendar: Calendar
        let start: Date

        init() {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "America/New_York")!
            self.calendar = calendar
            self.start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        }

        /// One launch. With `storeOpens` false the container factory throws for the on-disk request and
        /// returns an empty in-memory container for the fallback, which is what `AppServices.make` sees when
        /// the real store cannot be opened.
        func launch(storeOpens: Bool) -> AppServices {
            let start = self.start
            let calendar = self.calendar
            return AppServices.make(
                engine: engine,
                inMemory: false,
                defaults: defaults,
                isPad: false,
                makeContainer: { inMemory in
                    if !inMemory && !storeOpens { throw TestOpenFailure() }
                    return try BirdiModelContainer.make(inMemory: true)
                },
                now: { start },
                calendar: { calendar }
            )
        }

        /// A healthy first launch that creates the default alarm: ten alarms live in the engine and ten
        /// entries sit in the per-device store. Then one more live alarm that Birdi has no record of.
        func healthyLaunchThenAnOrphan() async -> (entries: [ScheduledOccurrence], orphan: UUID) {
            let first = launch(storeOpens: true)
            await first.library.create(AlarmDraft.newAlarm())
            let orphan = UUID()
            engine.insertUntracked(id: orphan, fireDate: start.addingTimeInterval(3 * 24 * 3600))
            return (first.scheduler.scheduledEntries(), orphan)
        }
    }

    // MARK: Store gate (CR-01)

    func testAFailedStoreOpenPausesSchedulingBeforeAnyPassHasRun() async throws {
        let rig = LaunchRig()
        _ = await rig.healthyLaunchThenAnOrphan()

        let second = rig.launch(storeOpens: false)

        XCTAssertNotNil(second.storageProblem)
        XCTAssertEqual(second.scheduler.pause, .storageUnavailable)
        XCTAssertEqual(second.scheduler.passCount, 0)
    }

    func testTracerAPassOnAStoreThatFailedToOpenCancelsAndSchedulesNothing() async throws {
        let rig = LaunchRig()
        let (entriesBefore, orphan) = await rig.healthyLaunchThenAnOrphan()
        XCTAssertEqual(rig.engine.scheduled.count, 11)
        XCTAssertEqual(entriesBefore.count, 10)
        let liveBefore = Set(rig.engine.scheduled.keys)
        let callsBefore = rig.engine.scheduleCallCount

        let second = rig.launch(storeOpens: false)
        await second.scheduler.resyncAll(reason: .launch)

        XCTAssertTrue(rig.engine.cancelledIDs.isEmpty, "a paused pass cancels nothing")
        XCTAssertEqual(rig.engine.scheduleCallCount, callsBefore)
        XCTAssertEqual(Set(rig.engine.scheduled.keys), liveBefore)
        XCTAssertNotNil(rig.engine.scheduled[orphan], "the orphan sweep is paused too")
        XCTAssertEqual(second.scheduler.scheduledEntries(), entriesBefore)
        XCTAssertNil(second.scheduler.lastResync)
        XCTAssertEqual(second.scheduler.passCount, 1)
        XCTAssertEqual(second.scheduler.pause, .storageUnavailable)
    }

    func testNegativeControlTheSamePassOnAnEmptyHealthyStoreCancelsEverything() async throws {
        let rig = LaunchRig()
        let (entriesBefore, orphan) = await rig.healthyLaunchThenAnOrphan()

        // The second launch's store opens fine and is empty, as the broken fallback is.
        let second = rig.launch(storeOpens: true)
        XCTAssertNil(second.scheduler.pause)
        await second.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(rig.engine.cancelledIDs.count, 11)
        XCTAssertEqual(Set(rig.engine.cancelledIDs), Set(entriesBefore.map(\.alarmKitID)).union([orphan]))
        XCTAssertTrue(rig.engine.scheduled.isEmpty)
        XCTAssertTrue(second.scheduler.scheduledEntries().isEmpty)
    }

    func testAnAlarmThatIsNotTrackedSurvivesAPausedPass() async throws {
        let rig = LaunchRig()
        let (_, orphan) = await rig.healthyLaunchThenAnOrphan()

        let second = rig.launch(storeOpens: false)
        await second.scheduler.resyncAll(reason: .launch)
        await second.scheduler.resyncAll(reason: .foreground)

        XCTAssertNotNil(rig.engine.scheduled[orphan])
        XCTAssertFalse(rig.engine.cancelledIDs.contains(orphan))
    }

    func testCreatingAnAlarmOnAStoreThatFailedToOpenSchedulesAndCancelsNothing() async throws {
        let rig = LaunchRig()
        let (entriesBefore, _) = await rig.healthyLaunchThenAnOrphan()
        let liveBefore = Set(rig.engine.scheduled.keys)
        let callsBefore = rig.engine.scheduleCallCount

        let second = rig.launch(storeOpens: false)
        await second.library.create(AlarmDraft.newAlarm())

        XCTAssertEqual(rig.engine.scheduleCallCount, callsBefore)
        XCTAssertTrue(rig.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(Set(rig.engine.scheduled.keys), liveBefore)
        XCTAssertEqual(second.scheduler.scheduledEntries(), entriesBefore)
    }

    func testTurningRingAlarmsOffOnAStoreThatFailedToOpenCancelsNothing() async throws {
        let rig = LaunchRig()
        let (entriesBefore, _) = await rig.healthyLaunchThenAnOrphan()
        let liveBefore = Set(rig.engine.scheduled.keys)

        let second = rig.launch(storeOpens: false)
        second.settings.ringAlarmsOnThisDevice = false
        await second.scheduler.resyncAll(reason: .settingsChange)

        XCTAssertTrue(rig.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(Set(rig.engine.scheduled.keys), liveBefore)
        XCTAssertEqual(second.scheduler.scheduledEntries(), entriesBefore)
        XCTAssertEqual(second.scheduler.pause, .storageUnavailable)
    }

    func testAHealthyLaunchHasNoPause() async throws {
        let rig = LaunchRig()
        let services = rig.launch(storeOpens: true)

        XCTAssertNil(services.storageProblem)
        XCTAssertNil(services.scheduler.pause)
        await services.scheduler.resyncAll(reason: .launch)
        XCTAssertNil(services.scheduler.pause)
    }
}

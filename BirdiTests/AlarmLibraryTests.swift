import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

@MainActor
final class AlarmLibraryTests: XCTestCase {
    private func makeLibrary(_ h: SchedulerHarness) -> AlarmLibrary {
        AlarmLibrary(modelContext: h.context, scheduler: h.scheduler)
    }

    private func rows(_ h: SchedulerHarness) throws -> [WakeAlarm] {
        try h.context.fetch(FetchDescriptor<WakeAlarm>())
    }

    /// Puts a Skip Next on the alarm through the BirdiCore rule and resyncs, like the Home card does.
    private func applySkip(_ alarm: WakeAlarm, in h: SchedulerHarness) async throws {
        let skipped = skipNext(alarm.spec, now: h.clock.now, calendar: h.calendar)
        alarm.skippedOccurrence = skipped.skippedOccurrence
        try h.context.save()
        await h.scheduler.resyncAll(reason: .edit)
    }

    func testCreateInsertsOneAlarmAsksForPermissionOnceAndSchedules() async throws {
        let h = try SchedulerHarness(authorization: .notDetermined)
        let library = makeLibrary(h)

        let alarm = await library.create(AlarmDraft.newAlarm())

        XCTAssertEqual(try rows(h).count, 1)
        XCTAssertEqual(try rows(h).first?.id, alarm.id)
        XCTAssertEqual(h.engine.requestCount, 1)
        XCTAssertEqual(h.scheduler.authorization, .authorized)
        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertEqual(h.store.load().count, 10)
        XCTAssertNil(library.lastSaveError)

        // A second alarm does not prompt again.
        var second = AlarmDraft.newAlarm()
        second.hour = 8
        second.minute = 30
        await library.create(second)
        XCTAssertEqual(h.engine.requestCount, 1)
        XCTAssertEqual(try rows(h).count, 2)
        XCTAssertEqual(h.engine.scheduled.count, 20)
    }

    func testCreateWhilePermissionIsDeniedSavesTheAlarmAndSchedulesNothing() async throws {
        let h = try SchedulerHarness(authorization: .notDetermined)
        h.engine.authorizationOnRequest = .denied
        let library = makeLibrary(h)

        await library.create(AlarmDraft.newAlarm())

        XCTAssertEqual(try rows(h).count, 1)
        XCTAssertTrue(h.engine.scheduled.isEmpty)
        XCTAssertEqual(h.scheduler.authorization, .denied)
        XCTAssertNil(library.lastSaveError)
    }

    func testUpdateWithANewTimeReplacesOccurrencesAndClearsAPendingSkip() async throws {
        let h = try SchedulerHarness()
        let library = makeLibrary(h)
        let alarm = await library.create(AlarmDraft.newAlarm())
        try await applySkip(alarm, in: h)
        XCTAssertNotNil(alarm.skippedOccurrence)
        XCTAssertEqual(h.engine.scheduled.count, 9, "the skipped occurrence should be missing")
        let oldIDs = Set(h.engine.scheduled.keys)

        var draft = alarm.draft
        draft.hour = 6
        await library.update(alarm, with: draft)

        XCTAssertNil(alarm.skippedOccurrence)
        XCTAssertEqual(alarm.hour, 6)
        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertTrue(oldIDs.isDisjoint(with: Set(h.engine.scheduled.keys)))
        XCTAssertTrue(oldIDs.isSubset(of: Set(h.engine.cancelledIDs)))
        for request in h.requestsByFireDate {
            XCTAssertEqual(h.calendar.component(.hour, from: request.fireDate), 6)
        }
    }

    func testUpdateValidatesTheDraft() async throws {
        let h = try SchedulerHarness()
        let library = makeLibrary(h)
        let alarm = await library.create(AlarmDraft.newAlarm())

        var draft = alarm.draft
        draft.hour = 99
        draft.label = String(repeating: "x", count: 200)
        await library.update(alarm, with: draft)

        XCTAssertEqual(alarm.hour, 23)
        XCTAssertEqual(alarm.label.count, AlarmDraft.maxLabelLength)
    }

    func testTurningAnAlarmOffCancelsItsOccurrencesAndClearsTheSkip() async throws {
        let h = try SchedulerHarness()
        let library = makeLibrary(h)
        let alarm = await library.create(AlarmDraft.newAlarm())
        try await applySkip(alarm, in: h)
        XCTAssertNotNil(alarm.skippedOccurrence)

        await library.setEnabled(alarm, false)

        XCTAssertFalse(alarm.isEnabled)
        XCTAssertNil(alarm.skippedOccurrence)
        XCTAssertTrue(h.engine.scheduled.isEmpty)
        XCTAssertTrue(h.store.load().isEmpty)

        await library.setEnabled(alarm, true)

        XCTAssertTrue(alarm.isEnabled)
        XCTAssertEqual(h.engine.scheduled.count, 10, "turning back on is a fresh start with no skip")
    }

    func testDeletingAnAlarmCancelsOnlyItsOccurrences() async throws {
        let h = try SchedulerHarness()
        let library = makeLibrary(h)
        let doomed = await library.create(AlarmDraft.newAlarm())
        var other = AlarmDraft.newAlarm()
        other.hour = 8
        other.minute = 30
        let survivor = await library.create(other)
        XCTAssertEqual(h.engine.scheduled.count, 20)
        let survivorIDs = Set(h.store.load().filter { $0.occurrence.alarmID == survivor.id }.map(\.alarmKitID))
        XCTAssertEqual(survivorIDs.count, 10)

        await library.delete(doomed)

        XCTAssertEqual(try rows(h).map(\.id), [survivor.id])
        XCTAssertEqual(Set(h.engine.scheduled.keys), survivorIDs)
        XCTAssertTrue(h.engine.cancelledIDs.allSatisfy { !survivorIDs.contains($0) })
        XCTAssertEqual(h.store.load().count, 10)
    }

    func testRapidTogglesEndWithTheScheduleMatchingTheFinalValue() async throws {
        let h = try SchedulerHarness()
        let library = makeLibrary(h)
        let alarm = await library.create(AlarmDraft.newAlarm())

        var tasks: [Task<Void, Never>] = []
        for index in 0..<5 {
            let enabled = index % 2 == 1  // false, true, false, true, false
            tasks.append(Task { await library.setEnabled(alarm, enabled) })
            await Task.yield()
        }
        for task in tasks { await task.value }

        XCTAssertFalse(alarm.isEnabled)
        XCTAssertTrue(h.engine.scheduled.isEmpty)
        XCTAssertTrue(h.store.load().isEmpty)

        // And the other way round, ending on.
        var more: [Task<Void, Never>] = []
        for index in 0..<5 {
            let enabled = index % 2 == 0  // true, false, true, false, true
            more.append(Task { await library.setEnabled(alarm, enabled) })
            await Task.yield()
        }
        for task in more { await task.value }

        XCTAssertTrue(alarm.isEnabled)
        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertEqual(h.store.load().count, 10)
    }

    func testEveryMutationAlsoLeavesTheStoreMatchingTheEngine() async throws {
        let h = try SchedulerHarness()
        let library = makeLibrary(h)
        let alarm = await library.create(AlarmDraft.newAlarm())
        XCTAssertEqual(Set(h.store.load().map(\.alarmKitID)), Set(h.engine.scheduled.keys))

        await library.setEnabled(alarm, false)
        XCTAssertEqual(Set(h.store.load().map(\.alarmKitID)), Set(h.engine.scheduled.keys))

        await library.setEnabled(alarm, true)
        XCTAssertEqual(Set(h.store.load().map(\.alarmKitID)), Set(h.engine.scheduled.keys))

        await library.delete(alarm)
        XCTAssertEqual(Set(h.store.load().map(\.alarmKitID)), Set(h.engine.scheduled.keys))
        XCTAssertTrue(h.engine.scheduled.isEmpty)
    }
}

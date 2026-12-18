import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// A clock the tests can move. Lives on the main actor like the scheduler that reads it.
@MainActor
final class TestClock {
    var now: Date

    init(_ now: Date) {
        self.now = now
    }
}

/// One scheduler wired to a fake engine, an in-memory SwiftData container and a throwaway UserDefaults
/// suite. Monday 2026-12-21 12:00 in New York, so the default Monday to Friday 07:00 alarm has exactly
/// ten occurrences in the 14 day window.
@MainActor
struct SchedulerHarness {
    let container: ModelContainer
    let context: ModelContext
    let engine: FakeAlarmEngine
    let defaults: UserDefaults
    let store: ScheduledOccurrenceStore
    let settings: DeviceSettings
    let catalog: SoundCatalog
    let clock: TestClock
    let calendar: Calendar
    let scheduler: AlarmScheduler

    static let toneCatalog = SoundCatalog(
        schemaVersion: 1,
        sounds: [
            SoundEntry(id: "crisp_chime", file: "crisp_chime.caf", kind: .tone, title: "Crisp Chime"),
            SoundEntry(id: "soft_bell", file: "soft_bell.caf", kind: .tone, title: "Soft Bell"),
        ]
    )

    static func newCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    init(
        authorization: EngineAuthorization = .authorized,
        isPad: Bool = false,
        policy: WindowPolicy = .standard
    ) throws {
        let calendar = Self.newCalendar()
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let container = try BirdiModelContainer.make(inMemory: true)
        let context = ModelContext(container)
        let engine = FakeAlarmEngine(authorization: authorization)
        let store = ScheduledOccurrenceStore(defaults: defaults)
        let settings = DeviceSettings(defaults: defaults, isPad: isPad)
        let clock = TestClock(start)

        self.container = container
        self.context = context
        self.engine = engine
        self.defaults = defaults
        self.store = store
        self.settings = settings
        self.catalog = Self.toneCatalog
        self.clock = clock
        self.calendar = calendar
        self.scheduler = AlarmScheduler(
            modelContext: context,
            engine: engine,
            store: store,
            settings: settings,
            catalog: Self.toneCatalog,
            policy: policy,
            now: { clock.now },
            calendar: { calendar }
        )
    }

    /// Inserts and saves an alarm built from a draft.
    @discardableResult
    func insertAlarm(_ draft: AlarmDraft = AlarmDraft.newAlarm()) throws -> WakeAlarm {
        let alarm = WakeAlarm(draft: draft)
        context.insert(alarm)
        try context.save()
        return alarm
    }

    /// The fake engine's scheduled requests, soonest first.
    var requestsByFireDate: [EngineAlarmRequest] {
        engine.scheduled.values.sorted { $0.fireDate < $1.fireDate }
    }
}

@MainActor
final class AlarmSchedulerTests: XCTestCase {
    // MARK: Tracer (SCHED-02, SCHED-03, SCHED-06)

    func testTracerOneSavedAlarmBecomesTenFixedAlarmsRecordedInTheStore() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduled.count, 10)
        for request in h.requestsByFireDate {
            let parts = h.calendar.dateComponents([.hour, .minute, .weekday], from: request.fireDate)
            XCTAssertEqual(parts.hour, 7)
            XCTAssertEqual(parts.minute, 0)
            XCTAssertTrue((2...6).contains(parts.weekday ?? 0), "weekday \(String(describing: parts.weekday))")
        }

        let stored = h.store.load()
        XCTAssertEqual(stored.count, 10)
        XCTAssertEqual(Set(stored.map(\.alarmKitID)), Set(h.engine.scheduled.keys))
        XCTAssertEqual(stored.map(\.occurrence.fireDate), stored.map(\.occurrence.fireDate).sorted())
        XCTAssertEqual(h.scheduler.scheduledEntries(), stored)

        // A second pass with unchanged data schedules and cancels nothing.
        let calls = h.engine.scheduleCallCount
        await h.scheduler.resyncAll(reason: .launch)
        XCTAssertEqual(h.engine.scheduleCallCount, calls)
        XCTAssertTrue(h.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(h.store.load(), stored)
        XCTAssertNil(h.scheduler.lastIssue)
        XCTAssertNotNil(h.scheduler.lastResync)
    }

    func testRequestCarriesTitleToneAndLockScreenMetadata() async throws {
        let h = try SchedulerHarness()
        var draft = AlarmDraft.newAlarm()
        draft.label = "Gym"
        draft.heavySleeper.isEnabled = true
        try h.insertAlarm(draft)

        await h.scheduler.resyncAll(reason: .launch)

        let first = try XCTUnwrap(h.requestsByFireDate.first)
        XCTAssertEqual(first.title, "Gym")
        XCTAssertEqual(first.toneFileName, "crisp_chime.caf")
        XCTAssertEqual(first.metadata.label, "Gym")
        XCTAssertTrue(first.metadata.hasChallenge)
        XCTAssertEqual(first.metadata.sunriseTime, first.fireDate.addingTimeInterval(-20 * 60))
    }

    func testEditingTheTimeCancelsOldOccurrencesAndSchedulesNewOnes() async throws {
        let h = try SchedulerHarness()
        let alarm = try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        let oldIDs = Set(h.engine.scheduled.keys)

        var draft = alarm.draft
        draft.hour = 6
        alarm.apply(draft)
        try h.context.save()
        await h.scheduler.resyncAll(reason: .edit)

        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertTrue(oldIDs.isDisjoint(with: Set(h.engine.scheduled.keys)))
        XCTAssertEqual(Set(h.engine.cancelledIDs), oldIDs)
        for request in h.requestsByFireDate {
            XCTAssertEqual(h.calendar.component(.hour, from: request.fireDate), 6)
        }
        XCTAssertEqual(h.store.load().count, 10)
    }
}

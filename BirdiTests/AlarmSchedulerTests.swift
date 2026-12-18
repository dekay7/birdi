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

    // MARK: Single flight (HOME-01 concurrency)

    func testConcurrentResyncsCoalesceIntoExactlyTwoPasses() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()

        let first = Task { await h.scheduler.resyncAll(reason: .edit) }
        let second = Task { await h.scheduler.resyncAll(reason: .edit) }
        // Let the first pass get going, then ask for a third while it runs.
        var spins = 0
        while h.engine.scheduleCallCount == 0 && spins < 1000 {
            await Task.yield()
            spins += 1
        }
        XCTAssertGreaterThan(h.engine.scheduleCallCount, 0, "the first pass never started scheduling")
        let third = Task { await h.scheduler.resyncAll(reason: .edit) }

        await first.value
        await second.value
        await third.value

        XCTAssertEqual(h.scheduler.passCount, 2)
        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertEqual(h.store.load().count, 10)
    }

    func testRapidEditsEndWithTheScheduleMatchingTheFinalData() async throws {
        let h = try SchedulerHarness()
        let alarm = try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)

        var tasks: [Task<Void, Never>] = []
        for hour in [5, 6, 8, 9, 10] {
            var draft = alarm.draft
            draft.hour = hour
            alarm.apply(draft)
            try h.context.save()
            tasks.append(Task { await h.scheduler.resyncAll(reason: .edit) })
            // Let a pass start before the next edit lands.
            await Task.yield()
        }
        for task in tasks { await task.value }

        XCTAssertEqual(h.engine.scheduled.count, 10)
        for request in h.requestsByFireDate {
            XCTAssertEqual(h.calendar.component(.hour, from: request.fireDate), 10)
        }
        XCTAssertEqual(h.store.load().count, 10)
    }

    // MARK: Authorization (SCHED-07)

    func testConcurrentAuthorizationRequestsAskOnceAndShareTheAnswer() async throws {
        let h = try SchedulerHarness(authorization: .notDetermined)

        let a = Task { await h.scheduler.requestAuthorizationIfNeeded() }
        let b = Task { await h.scheduler.requestAuthorizationIfNeeded() }
        let c = Task { await h.scheduler.requestAuthorizationIfNeeded() }
        let results = [await a.value, await b.value, await c.value]

        XCTAssertEqual(h.engine.requestCount, 1)
        XCTAssertEqual(results, [.authorized, .authorized, .authorized])
        XCTAssertEqual(h.scheduler.authorization, .authorized)

        // Once answered, asking again does not prompt again.
        let again = await h.scheduler.requestAuthorizationIfNeeded()
        XCTAssertEqual(again, .authorized)
        XCTAssertEqual(h.engine.requestCount, 1)
    }

    func testDeniedAnswerIsSharedAndExposedForTheBanner() async throws {
        let h = try SchedulerHarness(authorization: .notDetermined)
        h.engine.authorizationOnRequest = .denied

        let result = await h.scheduler.requestAuthorizationIfNeeded()

        XCTAssertEqual(result, .denied)
        XCTAssertEqual(h.scheduler.authorization, .denied)
    }

    func testNotAuthorizedSchedulesNothingAndLeavesTheAlarmsAlone() async throws {
        for state in [EngineAuthorization.denied, .notDetermined] {
            let h = try SchedulerHarness(authorization: state)
            let alarm = try h.insertAlarm()
            let before = alarm.draft

            await h.scheduler.resyncAll(reason: .launch)

            XCTAssertTrue(h.engine.scheduled.isEmpty)
            XCTAssertEqual(h.engine.scheduleCallCount, 0)
            XCTAssertEqual(h.scheduler.authorization, state)
            XCTAssertTrue(h.store.load().isEmpty)
            let rows = try h.context.fetch(FetchDescriptor<WakeAlarm>())
            XCTAssertEqual(rows.count, 1)
            XCTAssertEqual(rows.first?.draft, before)
            XCTAssertEqual(h.engine.requestCount, 0, "a resync must not prompt for permission")
        }
    }

    func testAuthorizationBecomingAvailableTriggersAResync() async throws {
        let h = try SchedulerHarness(authorization: .denied)
        try h.insertAlarm()
        h.scheduler.startObserving()
        defer { h.scheduler.stopObserving() }
        await Task.yield()

        h.engine.emitAuthorization(.authorized)

        let done = await waitUntil { h.engine.scheduled.count == 10 }
        XCTAssertTrue(done, "no resync followed the authorization change")
        XCTAssertEqual(h.scheduler.authorization, .authorized)
    }

    func testLiveAlarmChangesTriggerADebouncedResync() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        h.scheduler.liveAlarmDebounce = .milliseconds(30)
        h.scheduler.startObserving()
        defer { h.scheduler.stopObserving() }
        await Task.yield()

        for _ in 0..<3 { await h.engine.emitLiveAlarms() }

        let done = await waitUntil { h.engine.scheduled.count == 10 }
        XCTAssertTrue(done, "no resync followed the live alarm change")
    }

    // MARK: Ring Alarms on This Device (SET-01)

    func testRingToggleOffCancelsThisDevicesAlarmsButKeepsTheData() async throws {
        let h = try SchedulerHarness()
        let alarm = try h.insertAlarm()
        let before = alarm.draft
        await h.scheduler.resyncAll(reason: .launch)
        XCTAssertEqual(h.engine.scheduled.count, 10)

        h.settings.ringAlarmsOnThisDevice = false
        await h.scheduler.resyncAll(reason: .settingsChange)

        XCTAssertTrue(h.engine.scheduled.isEmpty)
        XCTAssertEqual(h.engine.cancelledIDs.count, 10)
        XCTAssertTrue(h.store.load().isEmpty)
        let rows = try h.context.fetch(FetchDescriptor<WakeAlarm>())
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.draft, before)
        XCTAssertNil(rows.first?.skippedOccurrence)

        // Resyncing again while off schedules nothing.
        await h.scheduler.resyncAll(reason: .foreground)
        XCTAssertTrue(h.engine.scheduled.isEmpty)

        h.settings.ringAlarmsOnThisDevice = true
        await h.scheduler.resyncAll(reason: .settingsChange)
        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertEqual(h.store.load().count, 10)
    }

    func testRingToggleOffNeverCancelsAnAlertingAlarm() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        let ringingID = try XCTUnwrap(h.store.load().first?.alarmKitID)
        h.engine.setState(.alerting, for: ringingID)

        h.settings.ringAlarmsOnThisDevice = false
        await h.scheduler.resyncAll(reason: .settingsChange)

        XCTAssertEqual(Set(h.engine.scheduled.keys), [ringingID])
        XCTAssertFalse(h.engine.cancelledIDs.contains(ringingID))
    }

    func testSettingRingToItsCurrentValueTriggersNothing() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        let key = DeviceSettings.ringAlarmsKey

        await h.scheduler.setRingAlarmsOnThisDevice(true)
        XCTAssertEqual(h.scheduler.passCount, 0)
        XCTAssertNil(h.defaults.object(forKey: key))

        await h.scheduler.setRingAlarmsOnThisDevice(false)
        XCTAssertEqual(h.scheduler.passCount, 1)
        XCTAssertEqual(h.defaults.object(forKey: key) as? Bool, false)

        await h.scheduler.setRingAlarmsOnThisDevice(false)
        XCTAssertEqual(h.scheduler.passCount, 1)
    }

    func testRingDefaultsFollowTheDeviceKindAndAStoredValueWins() throws {
        let phone = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        XCTAssertTrue(DeviceSettings(defaults: phone, isPad: false).ringAlarmsOnThisDevice)

        let pad = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        XCTAssertFalse(DeviceSettings(defaults: pad, isPad: true).ringAlarmsOnThisDevice)

        let padOn = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        padOn.set(true, forKey: DeviceSettings.ringAlarmsKey)
        XCTAssertTrue(DeviceSettings(defaults: padOn, isPad: true).ringAlarmsOnThisDevice)

        let phoneOff = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        phoneOff.set(false, forKey: DeviceSettings.ringAlarmsKey)
        XCTAssertFalse(DeviceSettings(defaults: phoneOff, isPad: false).ringAlarmsOnThisDevice)
    }

    func testAnIPadStartsQuietAndRingsOnceTurnedOn() async throws {
        let h = try SchedulerHarness(isPad: true)
        try h.insertAlarm()

        await h.scheduler.resyncAll(reason: .launch)
        XCTAssertTrue(h.engine.scheduled.isEmpty)

        h.settings.ringAlarmsOnThisDevice = true
        await h.scheduler.resyncAll(reason: .settingsChange)
        XCTAssertEqual(h.engine.scheduled.count, 10)
    }

    // MARK: Limits (T-01-18)

    func testLimitKeepsTheNearestAlarmsAndRecordsANonFatalIssue() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        h.engine.limit = 5

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduled.count, 5)
        XCTAssertEqual(h.scheduler.lastIssue, .limitReached(scheduled: 5))
        XCTAssertEqual(h.store.load().count, 5)
        let nearest = h.requestsByFireDate.map(\.fireDate)

        // The five kept stay put and the later five join them once there is room.
        h.engine.limit = nil
        await h.scheduler.resyncAll(reason: .foreground)
        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertEqual(Array(h.requestsByFireDate.prefix(5).map(\.fireDate)), nearest)
        XCTAssertNil(h.scheduler.lastIssue)
    }

    func testLimitStopsAddingMoreAfterTheFirstRefusal() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        h.engine.limit = 3

        await h.scheduler.resyncAll(reason: .launch)

        // 3 accepted plus exactly one refused call; no further attempts.
        XCTAssertEqual(h.engine.scheduleCallCount, 4)
        let fires = h.requestsByFireDate.map(\.fireDate)
        XCTAssertEqual(fires, fires.sorted())
        XCTAssertEqual(h.store.load().map(\.occurrence.fireDate), fires)
    }

    func testOtherEngineErrorsAreRecordedAndTheNextOccurrenceIsStillTried() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        h.engine.scheduleFailure = .other("boom")

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduleCallCount, 10)
        guard case .some(.engine) = h.scheduler.lastIssue else {
            return XCTFail("expected an engine issue, got \(String(describing: h.scheduler.lastIssue))")
        }
        XCTAssertTrue(h.store.load().isEmpty)
    }

    // MARK: Optional features never block the primary alarm (T-01-20)

    func testUnknownToneFallsBackToTheDefaultSound() async throws {
        let h = try SchedulerHarness()
        var draft = AlarmDraft.newAlarm()
        draft.audio.primaryAlarmSoundID = "no_such_tone"
        try h.insertAlarm(draft)

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertTrue(h.requestsByFireDate.allSatisfy { $0.toneFileName == nil })
    }

    func testAToneWithNoFileFallsBackToTheDefaultSound() async throws {
        let h = try SchedulerHarness()
        // Same scheduler wiring, but the catalog entry has an empty file name.
        let emptyFile = SoundCatalog(
            schemaVersion: 1,
            sounds: [SoundEntry(id: "crisp_chime", file: "", kind: .tone, title: "Crisp Chime")]
        )
        let scheduler = AlarmScheduler(
            modelContext: h.context,
            engine: h.engine,
            store: h.store,
            settings: h.settings,
            catalog: emptyFile,
            now: { h.clock.now },
            calendar: { h.calendar }
        )
        try h.insertAlarm()

        await scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertTrue(h.requestsByFireDate.allSatisfy { $0.toneFileName == nil })
    }

    func testSunriseAndChallengeSettingsNeverChangeWhetherThePrimaryIsScheduled() async throws {
        for sunrise in [true, false] {
            for challenge in [true, false] {
                let h = try SchedulerHarness()
                var draft = AlarmDraft.newAlarm()
                draft.sunrise.isEnabled = sunrise
                draft.heavySleeper.isEnabled = challenge
                try h.insertAlarm(draft)

                await h.scheduler.resyncAll(reason: .launch)

                XCTAssertEqual(h.engine.scheduled.count, 10, "sunrise \(sunrise) challenge \(challenge)")
                let first = try XCTUnwrap(h.requestsByFireDate.first)
                XCTAssertEqual(first.metadata.hasChallenge, challenge)
                XCTAssertEqual(first.metadata.sunriseTime != nil, sunrise)
            }
        }
    }

    func testWakeUpChecksAreScheduledWhenSwitchedOnAndTitledForTheLockScreen() async throws {
        let h = try SchedulerHarness()
        var draft = AlarmDraft.newAlarm()
        draft.wakeUpCheckEnabled = true
        try h.insertAlarm(draft)
        h.scheduler.includeWakeUpChecks = true

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduled.count, 20)
        let checks = h.requestsByFireDate.filter { $0.title == "Wake-Up Check" }
        XCTAssertEqual(checks.count, 10)
        XCTAssertTrue(checks.allSatisfy { !$0.metadata.hasChallenge && $0.metadata.sunriseTime == nil })
        XCTAssertEqual(h.store.load().filter { $0.occurrence.kind == .wakeUpCheck }.count, 10)
    }

    // MARK: Orphans and a bad store (T-01-19)

    func testUntrackedLiveAlarmsAreCancelledExceptExclusionsAndAlertingOnes() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        let orphan = UUID()
        let excluded = UUID()
        let ringing = UUID()
        let later = h.clock.now.addingTimeInterval(3600)
        h.engine.insertUntracked(id: orphan, fireDate: later)
        h.engine.insertUntracked(id: excluded, fireDate: later)
        h.engine.insertUntracked(id: ringing, fireDate: later)
        h.engine.setState(.alerting, for: ringing)
        h.scheduler.orphanExclusions = { [excluded] }

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertNil(h.engine.scheduled[orphan])
        XCTAssertNotNil(h.engine.scheduled[excluded])
        XCTAssertNotNil(h.engine.scheduled[ringing])
        XCTAssertFalse(h.engine.cancelledIDs.contains(excluded))
        XCTAssertFalse(h.engine.cancelledIDs.contains(ringing))
        XCTAssertEqual(h.store.load().count, 10)
    }

    func testAnAlertingScheduledAlarmIsNeverCancelledByAnEdit() async throws {
        let h = try SchedulerHarness()
        let alarm = try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        let ringingID = try XCTUnwrap(h.store.load().first?.alarmKitID)
        h.engine.setState(.alerting, for: ringingID)

        var draft = alarm.draft
        draft.hour = 9
        alarm.apply(draft)
        try h.context.save()
        await h.scheduler.resyncAll(reason: .edit)

        XCTAssertFalse(h.engine.cancelledIDs.contains(ringingID))
        XCTAssertNotNil(h.engine.scheduled[ringingID])
        XCTAssertTrue(h.store.load().contains { $0.alarmKitID == ringingID })
    }

    func testCorruptStoreIsRebuiltAndLeftoverAlarmsAreCancelled() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        let oldIDs = Set(h.engine.scheduled.keys)
        h.defaults.set(Data("not json".utf8), forKey: "birdi.scheduledOccurrences.v1")
        XCTAssertTrue(h.store.load().isEmpty)

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertTrue(oldIDs.isDisjoint(with: Set(h.engine.scheduled.keys)))
        XCTAssertEqual(Set(h.engine.cancelledIDs), oldIDs)
        XCTAssertEqual(h.store.load().count, 10)
    }

    func testEmptyStoreIsRebuiltTheSameWay() async throws {
        let h = try SchedulerHarness()
        try h.insertAlarm()
        await h.scheduler.resyncAll(reason: .launch)
        h.defaults.removeObject(forKey: "birdi.scheduledOccurrences.v1")

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(h.engine.scheduled.count, 10)
        XCTAssertEqual(h.store.load().count, 10)
    }

    // MARK: Event handler hook (plan 01-11)

    func testEventHandlerSeesTheReconcileResultAndItsEditsAreHonoredInTheSamePass() async throws {
        let h = try SchedulerHarness()
        let alarm = try h.insertAlarm()
        var calls = 0
        h.scheduler.eventHandler = { _ in
            calls += 1
            alarm.isEnabled = false
        }

        await h.scheduler.resyncAll(reason: .launch)

        XCTAssertEqual(calls, 1)
        XCTAssertTrue(h.engine.scheduled.isEmpty, "the pass should see the alarm the handler switched off")
        XCTAssertEqual(h.scheduler.passCount, 1)
    }
}

/// Polls until `condition` holds or `timeout` passes.
@MainActor
func waitUntil(timeout: Duration = .seconds(5), _ condition: @MainActor () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now.advanced(by: timeout)
    while !condition() {
        if ContinuousClock.now > deadline { return false }
        try? await Task.sleep(for: .milliseconds(20))
    }
    return true
}

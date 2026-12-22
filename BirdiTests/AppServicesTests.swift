import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// The composition root and the editor-to-schedule flow, run against the fake engine with a fixed clock:
/// Monday 2026-12-21 12:00 in New York, so the default alarm (7:00 AM, Monday to Friday) has exactly 10
/// occurrences in the 14 day window.
@MainActor
final class AppServicesTests: XCTestCase {
    private struct Rig {
        let services: AppServices
        let engine: FakeAlarmEngine
    }

    private func makeRig(authorization: EngineAuthorization = .authorized) -> Rig {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let engine = FakeAlarmEngine(authorization: authorization)
        let suite = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: suite,
            isPad: false,
            now: { start },
            calendar: { calendar }
        )
        return Rig(services: services, engine: engine)
    }

    private func rows(_ services: AppServices) throws -> [WakeAlarm] {
        try services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>())
    }

    func testTracerCreatingTheDefaultAlarmSavesOneAlarmAndSchedulesTen() async throws {
        let rig = makeRig()

        await rig.services.library.create(AlarmDraft.newAlarm())

        let saved = try rows(rig.services)
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved.first?.hour, 7)
        XCTAssertEqual(saved.first?.minute, 0)
        XCTAssertEqual(saved.first?.repeatDays, [2, 3, 4, 5, 6])
        XCTAssertEqual(rig.engine.scheduled.count, 10)
        XCTAssertEqual(rig.services.scheduler.scheduledEntries().count, 10)
        XCTAssertNil(rig.services.library.lastSaveError)
    }

    func testSavingAnUnchangedAlarmThroughTheLibrarySchedulesAndCancelsNothing() async throws {
        let rig = makeRig()
        let alarm = await rig.services.library.create(AlarmDraft.newAlarm())
        let scheduledBefore = rig.engine.scheduleCallCount
        let idsBefore = Set(rig.engine.scheduled.keys)

        let unchanged = alarm.draft.validated()
        XCTAssertEqual(unchanged, alarm.draft, "a stored alarm is already a validated draft")
        await rig.services.library.update(alarm, with: unchanged)

        XCTAssertEqual(alarm.draft, unchanged)
        XCTAssertEqual(rig.engine.scheduleCallCount, scheduledBefore)
        XCTAssertTrue(rig.engine.cancelledIDs.isEmpty)
        XCTAssertEqual(Set(rig.engine.scheduled.keys), idsBefore)
    }

    func testDeletingAnAlarmRemovesItAndCancelsItsOccurrences() async throws {
        let rig = makeRig()
        let alarm = await rig.services.library.create(AlarmDraft.newAlarm())

        await rig.services.library.delete(alarm)

        XCTAssertTrue(try rows(rig.services).isEmpty)
        XCTAssertTrue(rig.engine.scheduled.isEmpty)
        XCTAssertTrue(rig.services.scheduler.scheduledEntries().isEmpty)
    }

    func testTheWakeHistoryRecorderIsInstalledAndKeptAlive() async throws {
        let rig = makeRig()

        XCTAssertNotNil(rig.services.scheduler.eventHandler)
        XCTAssertNotNil(rig.services.scheduler.liveObserver)

        // The recorder holds the library weakly. If the services stopped holding the recorder, clearing an
        // expired skip would silently do nothing, so prove the recorder is still reachable and working.
        let alarm = await rig.services.library.create(AlarmDraft.newAlarm())
        await rig.services.scheduler.resyncAll(reason: .launch)
        XCTAssertEqual(rig.services.recorder.handledOccurrences().dismissedEarly.count, 0)
        XCTAssertEqual(try rows(rig.services).first?.id, alarm.id)
    }

    func testTheBedsideCoordinatorIsInstalledAndKeptAlive() {
        let rig = makeRig()

        // Nothing else holds the coordinator, so it lives exactly as long as the services graph does. The
        // root cover and the Next Alarm card both reach it through `services.bedside`.
        weak var coordinator = rig.services.bedside
        XCTAssertNotNil(coordinator)
        XCTAssertTrue(rig.services.bedside === coordinator)

        // The default environment is a fake screen, so starting Bedside Mode in a test never dims a real one.
        XCTAssertTrue(rig.services.bedside.start(alarmID: UUID(), fireDate: Date(timeIntervalSince1970: 1_800_000_000)))
        rig.services.bedside.exitBedside(.swipeUp)
        XCTAssertNil(rig.services.bedside.session)
    }

    func testTheRingHookIsInstalledBesideTheRecordersLiveObserver() {
        let rig = makeRig()

        // Bedside Mode follows its alarm on a second hook; the recorder still owns `liveObserver`.
        XCTAssertNotNil(rig.services.scheduler.ringObserver)
        XCTAssertNotNil(rig.services.scheduler.liveObserver)

        // The hook reaches the coordinator without starting a session or touching the screen.
        rig.services.scheduler.ringObserver?([])
        XCTAssertNil(rig.services.bedside.session)
        XCTAssertNil(rig.services.bedside.ringingAlarmID)
    }

    func testNewAlarmsStartFromTheDefaults() {
        let draft = AlarmDraft.newAlarm()
        XCTAssertEqual(draft.hour, 7)
        XCTAssertEqual(draft.minute, 0)
        XCTAssertEqual(draft.repeatDays, [2, 3, 4, 5, 6])
        XCTAssertTrue(draft.sunrise.isEnabled)
        XCTAssertEqual(draft.sunrise.durationMinutes, 20)
    }

    func testBundledCatalogLoadsTheShippedTones() {
        let catalog = AppServices.bundledCatalog()
        XCTAssertEqual(catalog.tones.count, 4)
        XCTAssertNotNil(catalog.alarmToneFileName(for: "crisp_chime"))
    }

    func testAMissingManifestFallsBackToAnEmptyCatalog() {
        let empty = Bundle(for: AppServicesTests.self)
        // The test bundle carries no sounds.json, so alarms would ring with the system sound.
        XCTAssertEqual(AppServices.bundledCatalog(bundle: empty), .empty)
    }
}

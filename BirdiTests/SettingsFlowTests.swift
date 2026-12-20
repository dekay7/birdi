import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// "Ring Alarms on This Device" (SET-01) and the AlarmKit Lab wiring, through the same code the Settings
/// screen calls, on the fake engine. The clock is Monday 2026-12-21 12:00 in New York, so the default alarm
/// (07:00 Monday to Friday) has exactly 10 occurrences in the 14 day window.
@MainActor
final class SettingsFlowTests: XCTestCase {
    private struct Rig {
        let services: AppServices
        let engine: FakeAlarmEngine
        let defaults: UserDefaults
    }

    private func makeRig(isPad: Bool = false, defaults: UserDefaults? = nil) -> Rig {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let engine = FakeAlarmEngine(authorization: .authorized)
        let suite = defaults ?? UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: suite,
            isPad: isPad,
            now: { start },
            calendar: { calendar }
        )
        return Rig(services: services, engine: engine, defaults: suite)
    }

    private func rows(_ services: AppServices) throws -> [WakeAlarm] {
        try services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>())
    }

    // MARK: Tracer (SET-01)

    func testTracerTurningRingOffCancelsEveryFakeAlarmAndKeepsTheRowsThenOnReschedules() async throws {
        let rig = makeRig()
        await rig.services.library.create(AlarmDraft.newAlarm())
        XCTAssertEqual(rig.engine.scheduled.count, 10)

        await applyRingSetting(false, services: rig.services)

        XCTAssertFalse(rig.services.settings.ringAlarmsOnThisDevice)
        XCTAssertEqual(rig.engine.scheduled.count, 0)
        XCTAssertTrue(rig.services.scheduler.scheduledEntries().isEmpty)
        XCTAssertEqual(try rows(rig.services).count, 1, "the alarm itself is never touched")
        XCTAssertTrue(try rows(rig.services).first?.isEnabled ?? false)

        await applyRingSetting(true, services: rig.services)

        XCTAssertTrue(rig.services.settings.ringAlarmsOnThisDevice)
        XCTAssertEqual(rig.engine.scheduled.count, 10)
        XCTAssertEqual(rig.services.scheduler.scheduledEntries().count, 10)
    }

    func testRapidOffOnOffEndsWithNothingScheduled() async throws {
        let rig = makeRig()
        await rig.services.library.create(AlarmDraft.newAlarm())
        XCTAssertEqual(rig.engine.scheduled.count, 10)

        let services = rig.services
        let first = Task { await applyRingSetting(false, services: services) }
        let second = Task { await applyRingSetting(true, services: services) }
        let third = Task { await applyRingSetting(false, services: services) }
        await first.value
        await second.value
        await third.value

        XCTAssertFalse(services.settings.ringAlarmsOnThisDevice)
        XCTAssertEqual(rig.engine.scheduled.count, 0)
        XCTAssertEqual(try rows(services).count, 1)
    }

    func testRapidOnOffOnEndsWithEverythingScheduled() async throws {
        let rig = makeRig()
        await rig.services.library.create(AlarmDraft.newAlarm())
        await applyRingSetting(false, services: rig.services)
        XCTAssertEqual(rig.engine.scheduled.count, 0)

        let services = rig.services
        let first = Task { await applyRingSetting(true, services: services) }
        let second = Task { await applyRingSetting(false, services: services) }
        let third = Task { await applyRingSetting(true, services: services) }
        await first.value
        await second.value
        await third.value

        XCTAssertTrue(services.settings.ringAlarmsOnThisDevice)
        XCTAssertEqual(rig.engine.scheduled.count, 10)
    }

    func testApplyingTheSettingRunsAResyncPass() async throws {
        let rig = makeRig()
        let before = rig.services.scheduler.passCount

        await applyRingSetting(false, services: rig.services)

        XCTAssertGreaterThan(rig.services.scheduler.passCount, before)
    }

    // MARK: Defaults (SET-01, DEC-12)

    func testDeviceDefaultIsOnForIPhoneAndOffForIPad() {
        XCTAssertTrue(makeRig(isPad: false).services.settings.ringAlarmsOnThisDevice)
        XCTAssertFalse(makeRig(isPad: true).services.settings.ringAlarmsOnThisDevice)
    }

    func testAnIPadUserCanTurnRingingOnAndItSurvivesARelaunch() async throws {
        let first = makeRig(isPad: true)
        await first.services.library.create(AlarmDraft.newAlarm())
        XCTAssertEqual(first.engine.scheduled.count, 0, "an iPad stays quiet by default")

        await applyRingSetting(true, services: first.services)
        XCTAssertEqual(first.engine.scheduled.count, 10)

        let relaunched = makeRig(isPad: true, defaults: first.defaults)
        XCTAssertTrue(relaunched.services.settings.ringAlarmsOnThisDevice)
    }

    // MARK: AlarmKit Lab wiring (plan 01-15 handoff)

    func testTheLabAndTheSchedulerShareOneRegistrySoAResyncKeepsLabAlarms() async throws {
        let rig = makeRig()
        await rig.services.library.create(AlarmDraft.newAlarm())
        let lab = rig.services.makeAlarmKitLab()
        let variant = try XCTUnwrap(lab.variants.last)

        await lab.scheduleTest(variant)

        let labIDs = rig.services.labRegistry.ids
        XCTAssertEqual(labIDs.count, 1)
        XCTAssertEqual(rig.engine.scheduled.count, 11)

        await rig.services.scheduler.resyncAll(reason: .launch)
        await applyRingSetting(false, services: rig.services)
        await applyRingSetting(true, services: rig.services)

        for id in labIDs {
            XCTAssertNotNil(rig.engine.scheduled[id], "a resync must not cancel a lab alarm as an orphan")
        }
        XCTAssertEqual(rig.engine.scheduled.count, 11)
        XCTAssertFalse(rig.services.scheduler.scheduledEntries().contains { labIDs.contains($0.alarmKitID) })
    }

    func testTheLabCountsOnlyRealAlarmsForItsLimitReport() async throws {
        let rig = makeRig()
        await rig.services.library.create(AlarmDraft.newAlarm())
        let lab = rig.services.makeAlarmKitLab()

        await lab.scheduleBurst(count: 2, spacingMinutes: 1)

        XCTAssertEqual(rig.services.scheduler.scheduledEntries().count, 10, "lab alarms never enter the store")
    }

    // MARK: Bedside Mode copy (SET-02, D-20, D-22)

    func testTheBedsideSettingsParagraphsAreTheThreeDocumentedWords() {
        XCTAssertEqual(
            BedsideSettingsCopy.unlocked,
            "Your phone stays unlocked while Bedside Mode is on. Anyone who picks it up can use it."
        )
        XCTAssertEqual(
            BedsideSettingsCopy.guidedAccess,
            "Tip: turn on Guided Access in Settings under Accessibility. "
                + "Then triple-click the side button in Birdi so it stays on screen."
        )
        XCTAssertEqual(
            BedsideSettingsCopy.uncovered,
            "Keep your phone uncovered on the nightstand so it does not get hot."
        )
    }

    func testTheEditorSaysPlainlyThatSunriseAndPreAlarmSoundPlayOnlyInBedsideMode() {
        XCTAssertEqual(
            BedsideModeCopy.note,
            "The pre-alarm sound plays only while Bedside Mode is on. Your alarm tone rings either way."
        )
        XCTAssertEqual(BedsideModeCopy.sunriseNote, "The screen sunrise plays only while Bedside Mode is on.")
        XCTAssertFalse(BedsideModeCopy.note.contains("later update"))
        XCTAssertFalse(BedsideModeCopy.sunriseNote.contains("later update"))
    }
}

import BirdiCore
import BirdiShared
import SwiftData
import SwiftUI
import XCTest

@testable import Birdi

/// The "Are you up?" prompt (CHK-02) on the fake AlarmKit engine and the fake notifier. The clock starts
/// Monday 2026-12-21 12:00 in New York. A weekday 07:00 alarm with the Wake-Up Check on first rings Tuesday
/// 07:00 (a 5 minute delay), so the notification is due 07:05:00 and the follow-up alarm rings 07:06:00.
@MainActor
final class WakeUpPromptCoordinatorTests: XCTestCase {
    private static let locale = Locale(identifier: "en_US")

    @MainActor
    private struct Rig {
        let services: AppServices
        let engine: FakeAlarmEngine
        let notifier: FakeWakeUpCheckNotifier
        let clock: TestClock
        let calendar: Calendar
        let prompts: WakeUpPromptCoordinator

        /// A time on Tuesday 2026-12-22 in New York.
        func tuesday(_ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
            calendar.date(
                from: DateComponents(year: 2026, month: 12, day: 22, hour: hour, minute: minute, second: second)
            )!
        }

        /// A Wake-Up Check alarm at `hour`:00, weekdays or one time.
        @discardableResult
        func addAlarm(label: String = "", oneTime: Bool = false, hour: Int = 7) async -> WakeAlarm {
            var draft = AlarmDraft.newAlarm()
            draft.label = label
            draft.hour = hour
            draft.minute = 0
            if oneTime { draft.repeatDays = [] }
            draft.wakeUpCheckEnabled = true
            draft.wakeUpCheckDelayMinutes = 5
            return await services.library.create(draft)
        }

        func records() throws -> [WakeRecord] {
            try services.container.mainContext.fetch(FetchDescriptor<WakeRecord>())
        }

        /// The check alarm the store holds for one ring.
        func checkEntry(_ alarm: WakeAlarm, ring: Date) -> ScheduledOccurrence? {
            services.scheduler.scheduledEntries().first {
                $0.occurrence.kind == .wakeUpCheck
                    && $0.occurrence.alarmID == alarm.id
                    && $0.occurrence.originalFireDate == ring
            }
        }

        func payload(_ alarm: WakeAlarm, ring: Date) -> WakeUpCheckPayload {
            WakeUpCheckPayload(alarmID: alarm.id, originalFireDate: ring)
        }

        /// Stores an answer for one check, the way the recorder or a confirmation would.
        func answer(_ alarm: WakeAlarm, ring: Date, passed: Bool) throws {
            let context = services.container.mainContext
            let record = WakeRecord(
                alarmID: alarm.id,
                scheduledTime: ring,
                dismissedTime: ring,
                dismissedEarly: false
            )
            record.wakeUpCheckPassed = passed
            context.insert(record)
            try context.save()
        }

        /// How many times the engine was asked to cancel this alarm.
        func cancelCount(_ id: UUID) -> Int {
            engine.cancelledIDs.filter { $0 == id }.count
        }
    }

    private func makeRig() async -> Rig {
        var calendar = SchedulerHarness.newCalendar()
        calendar.locale = Self.locale
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let clock = TestClock(start)
        let engine = FakeAlarmEngine(authorization: .authorized)
        let notifier = FakeWakeUpCheckNotifier(authorization: .authorized)
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!,
            isPad: false,
            wakeUpNotifier: notifier,
            now: { clock.now },
            calendar: { calendar }
        )
        await services.wakeUpChecks.refreshAuthorization()
        let prompts = WakeUpPromptCoordinator(services: services, locale: Self.locale)
        return Rig(
            services: services,
            engine: engine,
            notifier: notifier,
            clock: clock,
            calendar: calendar,
            prompts: prompts
        )
    }

    // MARK: Tracer (CHK-02)

    func testTracerOpeningBirdiInTheWindowShowsThePromptAndImUpCancelsTheFollowUp() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm(label: "Gym")
        let ring = rig.tuesday(7)
        let check = try XCTUnwrap(rig.checkEntry(alarm, ring: ring))
        rig.clock.now = rig.tuesday(7, 5, 30)

        rig.prompts.handleScenePhase(.active)

        let prompt = try XCTUnwrap(rig.prompts.current)
        XCTAssertEqual(prompt.check.alarmID, alarm.id)
        XCTAssertEqual(prompt.check.originalFireDate, ring)
        XCTAssertEqual(prompt.check.followUpAt, ring.addingTimeInterval(360))
        XCTAssertEqual(
            prompt.text,
            WakeUpPromptText.make(
                label: "Gym",
                ring: ring,
                followUp: ring.addingTimeInterval(360),
                calendar: rig.calendar,
                locale: Self.locale
            )
        )
        XCTAssertTrue(rig.prompts.isPresentable)
        XCTAssertEqual(rig.cancelCount(check.alarmKitID), 0, "showing the prompt cancels nothing")

        await rig.prompts.confirmCurrent()

        XCTAssertEqual(rig.cancelCount(check.alarmKitID), 1, "the follow-up alarm is cancelled")
        let records = try rig.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.wakeUpCheckPassed, true)
        XCTAssertTrue(
            rig.notifier.notifications.isEmpty,
            "the notification is removed, as the notification button does"
        )
        XCTAssertNil(rig.prompts.current)
        XCTAssertFalse(rig.prompts.isPresentable)
    }

    func testEvaluatingAgainKeepsTheSamePrompt() async throws {
        let rig = await makeRig()
        await rig.addAlarm(label: "Gym")
        rig.clock.now = rig.tuesday(7, 5, 30)

        rig.prompts.handleScenePhase(.active)
        let first = try XCTUnwrap(rig.prompts.current)
        rig.prompts.evaluate()
        rig.prompts.evaluate()

        XCTAssertEqual(rig.prompts.current, first)
        XCTAssertEqual(rig.prompts.current?.id, first.id)
    }

    func testTheWindowStartsAtTheNotificationTimeAndEndsAtTheFollowUp() async throws {
        let rig = await makeRig()
        await rig.addAlarm()

        rig.clock.now = rig.tuesday(7, 0, 30)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNil(rig.prompts.current, "the alarm has only just rung, the question is not due")

        rig.clock.now = rig.tuesday(7, 5, 0)
        rig.prompts.evaluate()
        XCTAssertNotNil(rig.prompts.current, "the start is inclusive")

        rig.clock.now = rig.tuesday(7, 5, 59)
        rig.prompts.evaluate()
        XCTAssertNotNil(rig.prompts.current)

        rig.clock.now = rig.tuesday(7, 6, 0)
        rig.prompts.evaluate()
        XCTAssertNil(rig.prompts.current, "the follow-up alarm rings now, so it is too late to answer")
    }

    func testAnAnsweredCheckShowsNothing() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        rig.clock.now = rig.tuesday(7, 5, 30)

        try rig.answer(alarm, ring: ring, passed: false)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNil(rig.prompts.current, "a failed check is answered")

        let record = try XCTUnwrap(try rig.records().first)
        record.wakeUpCheckPassed = true
        try rig.services.container.mainContext.save()
        rig.prompts.evaluate()
        XCTAssertNil(rig.prompts.current, "a passed check is answered")
    }

    func testSwitchingTheCheckOffInTheEditorShowsNothing() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        var draft = alarm.draft
        draft.wakeUpCheckEnabled = false
        await rig.services.library.update(alarm, with: draft)
        rig.clock.now = rig.tuesday(7, 5, 30)

        rig.prompts.handleScenePhase(.active)

        XCTAssertNil(rig.prompts.current)
    }

    func testAOneTimeAlarmThatRangAndSwitchedItselfOffStillShowsItsCheck() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm(oneTime: true)
        let ring = rig.tuesday(7)
        let primary = try XCTUnwrap(
            rig.services.scheduler.scheduledEntries().first { $0.occurrence.kind == .primary }
        )

        // The alarm rings at 07:00 and the user stops it at 07:01. The pass that follows switches it off.
        rig.clock.now = ring
        await rig.engine.cancel(id: primary.alarmKitID)
        rig.clock.now = rig.tuesday(7, 1)
        await rig.services.scheduler.resyncAll(reason: .alarmEvent)
        XCTAssertFalse(alarm.isEnabled, "a one-time alarm switches itself off when it rings")
        XCTAssertNotNil(rig.checkEntry(alarm, ring: ring), "its check lives on")

        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)

        XCTAssertEqual(rig.prompts.current?.check.alarmID, alarm.id)
    }

    // MARK: Confirming through the prompt (CHK-02, T-01-26)

    func testConfirmingTheCurrentCheckTwiceAtOnceCancelsOnce() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        let check = try XCTUnwrap(rig.checkEntry(alarm, ring: ring))
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNotNil(rig.prompts.current)

        async let first: Void = rig.prompts.confirmCurrent()
        async let second: Void = rig.prompts.confirmCurrent()
        _ = await (first, second)

        XCTAssertEqual(rig.cancelCount(check.alarmKitID), 1)
        XCTAssertEqual(try rig.records().count, 1)
        XCTAssertEqual(try rig.records().first?.wakeUpCheckPassed, true)
        XCTAssertNil(rig.prompts.current)
    }

    func testAResyncAfterConfirmingDoesNotScheduleTheCheckAgain() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)

        await rig.prompts.confirmCurrent()
        await rig.services.scheduler.resyncAll(reason: .foreground)

        XCTAssertNil(rig.checkEntry(alarm, ring: ring))
        XCTAssertTrue(
            rig.engine.scheduled.values.filter { $0.title == "Wake-Up Check" }.allSatisfy { $0.fireDate != ring.addingTimeInterval(360) },
            "the answered check is not scheduled again"
        )
        rig.prompts.evaluate()
        XCTAssertNil(rig.prompts.current)
    }

    // MARK: Wiring

    func testTheServicesExposeThePromptAndAPassAfterAnotherConfirmationClosesIt() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        let wired = rig.services.wakeUpPrompts!
        rig.clock.now = rig.tuesday(7, 5, 30)

        wired.handleScenePhase(.active)
        XCTAssertEqual(wired.current?.check.alarmID, alarm.id)

        // The notification's I'm up button confirms through the coordinator. The pass that follows ends in
        // afterResync, which evaluates the rule again.
        await rig.services.wakeUpChecks.confirm(rig.payload(alarm, ring: ring))

        XCTAssertNil(wired.current, "the pass closed the prompt, whoever caused it")
    }
}

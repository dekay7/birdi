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
        /// What `prompts` waits on. Nothing wakes until the test releases it.
        let gate: SleepGate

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
        let gate = SleepGate()
        let prompts = WakeUpPromptCoordinator(
            services: services,
            locale: Self.locale,
            sleep: { seconds in await gate.sleep(seconds) }
        )
        return Rig(
            services: services,
            engine: engine,
            notifier: notifier,
            clock: clock,
            calendar: calendar,
            prompts: prompts,
            gate: gate
        )
    }

    /// Waits, in short real sleeps, until `condition` holds or about two seconds have passed.
    private func settle(_ condition: @MainActor () -> Bool) async {
        var waited = 0
        while !condition(), waited < 400 {
            try? await Task.sleep(for: .milliseconds(5))
            waited += 1
        }
    }

    /// Two alarms at 07:00 with the check on, sorted the way the rule sorts equal follow-up times.
    private func addTwoAlarms(_ rig: Rig) async -> [WakeAlarm] {
        let first = await rig.addAlarm(label: "First")
        let second = await rig.addAlarm(label: "Second")
        return [first, second].sorted { $0.id.uuidString < $1.id.uuidString }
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
        // A weekday alarm has later checks too, so look for this one's notification only.
        XCTAssertNil(
            rig.notifier.notifications[CheckNotification.id(alarmID: alarm.id, originalFireDate: ring)],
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

    func testTheWindowStartsWhenTheAlarmRingsAndEndsAtTheFollowUp() async throws {
        let rig = await makeRig()
        await rig.addAlarm()

        rig.clock.now = rig.tuesday(6, 59, 59)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNil(rig.prompts.current, "the alarm has not rung yet")

        rig.clock.now = rig.tuesday(7, 0, 0)
        rig.prompts.evaluate()
        XCTAssertNotNil(rig.prompts.current, "the start is inclusive, and the notification need not be due")

        rig.clock.now = rig.tuesday(7, 5, 0)
        rig.prompts.evaluate()
        XCTAssertNotNil(rig.prompts.current)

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

    // MARK: The notification tap re-evaluates the same rule (CHK-02)

    func testATapWhileACheckIsActiveShowsThePromptAndConfirmsNothing() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        let check = try XCTUnwrap(rig.checkEntry(alarm, ring: ring))
        rig.clock.now = rig.tuesday(7, 5, 30)
        XCTAssertNil(rig.prompts.current, "Birdi is already open and no scene change happened")

        rig.prompts.notificationTapped(rig.payload(alarm, ring: ring))

        XCTAssertEqual(rig.prompts.current?.check.alarmID, alarm.id)
        XCTAssertEqual(rig.cancelCount(check.alarmKitID), 0, "a tap confirms nothing")
        XCTAssertTrue(try rig.records().isEmpty, "a tap writes no record")
        XCTAssertNotNil(rig.checkEntry(alarm, ring: ring))
    }

    func testAfterNotYetATapOnThatCheckShowsItAgain() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        rig.prompts.notYet()
        XCTAssertNil(rig.prompts.current)

        rig.prompts.notificationTapped(rig.payload(alarm, ring: ring))

        XCTAssertEqual(rig.prompts.current?.check.alarmID, alarm.id)
    }

    func testAStaleOrUnknownTapShowsNothing() async throws {
        // The rule decides, so a stale tap shows a prompt only when some other check really is active. Here
        // the one real check has been answered, so nothing is active and every tap finds nothing.
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        rig.clock.now = rig.tuesday(7, 5, 30)
        try rig.answer(alarm, ring: ring, passed: true)

        // An alarm Birdi does not have, and an occurrence Birdi never scheduled.
        rig.prompts.notificationTapped(WakeUpCheckPayload(alarmID: UUID(), originalFireDate: ring))
        XCTAssertNil(rig.prompts.current)
        rig.prompts.notificationTapped(
            WakeUpCheckPayload(alarmID: alarm.id, originalFireDate: ring.addingTimeInterval(3_600))
        )
        XCTAssertNil(rig.prompts.current)

        // A check that was answered.
        rig.prompts.notificationTapped(rig.payload(alarm, ring: ring))
        XCTAssertNil(rig.prompts.current)
        XCTAssertEqual(try rig.records().count, 1, "only the answer written by the test")
    }

    func testATapAfterTheFollowUpRangShowsNothing() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        rig.clock.now = rig.tuesday(7, 6, 0)

        rig.prompts.notificationTapped(rig.payload(alarm, ring: rig.tuesday(7)))

        XCTAssertNil(rig.prompts.current, "the window closed when the follow-up alarm rang")
        XCTAssertNil(rig.prompts.expiryTask)
    }

    func testATapForAnUnknownCheckShowsTheCheckThatReallyIsActive() async throws {
        // Nothing remembers a tap: the prompt is whatever the rule lists, so a stale tap while another check
        // is active shows that one.
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        rig.clock.now = rig.tuesday(7, 5, 30)

        rig.prompts.notificationTapped(WakeUpCheckPayload(alarmID: UUID(), originalFireDate: rig.tuesday(7)))

        XCTAssertEqual(rig.prompts.current?.check.alarmID, alarm.id)
    }

    func testAColdLaunchNeedsNoMemoryOfTheTap() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        rig.clock.now = rig.tuesday(7, 5, 30)

        // The delegate's call comes before any scene transition, and the scene then leaves the prompt alone.
        rig.prompts.notificationTapped(rig.payload(alarm, ring: ring))
        let shown = try XCTUnwrap(rig.prompts.current)
        rig.prompts.handleScenePhase(.active)
        XCTAssertEqual(rig.prompts.current, shown)

        // And a second launch with only the scene transition and no tap shows the prompt as well.
        let other = await makeRig()
        await other.addAlarm()
        other.clock.now = other.tuesday(7, 5, 30)
        other.prompts.handleScenePhase(.active)
        XCTAssertNotNil(other.prompts.current)
    }

    // MARK: Not yet (CHK-02)

    func testNotYetClosesThePromptCancellingNothingAndWritingNothing() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        let check = try XCTUnwrap(rig.checkEntry(alarm, ring: ring))
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNotNil(rig.prompts.current)

        rig.prompts.notYet()

        XCTAssertNil(rig.prompts.current)
        XCTAssertFalse(rig.prompts.isPresentable)
        XCTAssertEqual(rig.cancelCount(check.alarmKitID), 0, "the follow-up alarm stays scheduled")
        XCTAssertNotNil(rig.engine.scheduled[check.alarmKitID])
        XCTAssertTrue(try rig.records().isEmpty, "no record is written")
        XCTAssertNotNil(rig.checkEntry(alarm, ring: ring), "the check stays in the scheduler's entries")
    }

    func testNotYetIsRememberedForTheForegroundSessionAndForgottenByTheBackground() async throws {
        let rig = await makeRig()
        await rig.addAlarm()
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        rig.prompts.notYet()
        XCTAssertNil(rig.prompts.current)

        await rig.services.scheduler.resyncAll(reason: .foreground)
        rig.prompts.evaluate()
        XCTAssertNil(rig.prompts.current, "a scheduler pass does not bring it back")

        rig.prompts.handleScenePhase(.inactive)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNil(rig.prompts.current, "Control Center style interruptions do not bring it back")

        rig.prompts.handleScenePhase(.background)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNotNil(rig.prompts.current, "a new foreground offers it again while it is still active")
    }

    func testNotYetSurvivesAPassOnTheWiredCoordinator() async throws {
        let rig = await makeRig()
        await rig.addAlarm()
        let wired = rig.services.wakeUpPrompts!
        rig.clock.now = rig.tuesday(7, 5, 30)
        wired.handleScenePhase(.active)
        XCTAssertNotNil(wired.current)
        wired.notYet()

        await rig.services.scheduler.resyncAll(reason: .foreground)

        XCTAssertNil(wired.current, "the pass ends in evaluate, which respects the set-aside check")
    }

    // MARK: Several checks (CHK-02)

    func testSeveralChecksShowInOrderAndConfirmingOneShowsTheNext() async throws {
        let rig = await makeRig()
        let ordered = await addTwoAlarms(rig)
        rig.clock.now = rig.tuesday(7, 5, 30)

        rig.prompts.handleScenePhase(.active)
        XCTAssertEqual(rig.prompts.current?.check.alarmID, ordered[0].id, "equal follow-up times go by alarm ID")
        rig.prompts.evaluate()
        rig.prompts.evaluate()
        XCTAssertEqual(rig.prompts.current?.check.alarmID, ordered[0].id, "it keeps showing the same one")

        await rig.prompts.confirmCurrent()

        XCTAssertEqual(rig.prompts.current?.check.alarmID, ordered[1].id, "confirming one shows the other")
        let passed = try rig.records().filter { $0.wakeUpCheckPassed == true }
        XCTAssertEqual(passed.map(\.alarmID), [ordered[0].id])
    }

    func testNotYetSetsEverySeveralChecksAsideAndANewForegroundOffersThemAgain() async throws {
        let rig = await makeRig()
        let ordered = await addTwoAlarms(rig)
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)

        rig.prompts.notYet()
        rig.prompts.evaluate()
        XCTAssertNil(rig.prompts.current, "both are set aside")

        rig.prompts.handleScenePhase(.background)
        rig.prompts.handleScenePhase(.active)
        XCTAssertEqual(rig.prompts.current?.check.alarmID, ordered[0].id)
    }

    func testATapOnTheSecondOfSeveralChecksShowsThatCheck() async throws {
        let rig = await makeRig()
        let ordered = await addTwoAlarms(rig)
        rig.clock.now = rig.tuesday(7, 5, 30)

        rig.prompts.notificationTapped(rig.payload(ordered[1], ring: rig.tuesday(7)))

        XCTAssertEqual(rig.prompts.current?.check.alarmID, ordered[1].id, "the person asked for that one")
    }

    // MARK: The timers (CHK-02)

    func testTheEndTimerClosesThePromptWhenTheFollowUpTimePasses() async throws {
        let rig = await makeRig()
        await rig.addAlarm(oneTime: true)
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNotNil(rig.prompts.current)
        await settle { rig.gate.requests.count >= 1 }
        XCTAssertEqual(rig.gate.requests, [30], "it waits until the follow-up time")
        XCTAssertNotNil(rig.prompts.expiryTask)
        XCTAssertNil(rig.prompts.startTask)

        rig.clock.now = rig.tuesday(7, 6, 0)
        rig.gate.releaseAll()
        await settle { rig.prompts.current == nil }

        XCTAssertNil(rig.prompts.current)
        XCTAssertFalse(rig.prompts.isPresentable)
        rig.prompts.evaluate()
        XCTAssertNil(rig.prompts.current, "it does not show again")
        XCTAssertNil(rig.prompts.expiryTask)
        XCTAssertNil(rig.prompts.startTask, "a one-time alarm has no later window")
    }

    func testTheEndTimerIsCancelledAndReplacedWhenThePromptClosesOrChanges() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm(oneTime: true)
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        let first = try XCTUnwrap(rig.prompts.expiryTask)
        XCTAssertFalse(first.isCancelled)

        rig.prompts.evaluate()
        XCTAssertEqual(rig.prompts.expiryTask, first, "nothing changed, so the timer stays")

        rig.prompts.notYet()
        XCTAssertTrue(first.isCancelled, "closing the prompt cancels its timer")
        XCTAssertNil(rig.prompts.expiryTask)

        rig.prompts.notificationTapped(rig.payload(alarm, ring: rig.tuesday(7)))
        let second = try XCTUnwrap(rig.prompts.expiryTask)
        XCTAssertNotEqual(second, first)
        XCTAssertFalse(second.isCancelled)
        rig.gate.releaseAll()
    }

    /// Added by user direction: the plan's rule had a timer for the end of the window and none for its start.
    func testTheStartTimerOpensThePromptWhileBirdiIsAlreadyOpen() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm(oneTime: true)
        rig.clock.now = rig.tuesday(6, 59, 0)
        rig.prompts.handleScenePhase(.active)
        XCTAssertNil(rig.prompts.current, "the alarm has not rung yet")
        await settle { rig.gate.requests.count >= 1 }
        XCTAssertEqual(rig.gate.requests, [60], "it waits until the alarm rings")
        XCTAssertNotNil(rig.prompts.startTask)
        XCTAssertNil(rig.prompts.expiryTask)

        rig.clock.now = rig.tuesday(7, 0, 0)
        rig.gate.releaseAll()
        await settle { rig.prompts.current != nil }

        XCTAssertEqual(rig.prompts.current?.check.alarmID, alarm.id, "no tap and no scene change was needed")
        XCTAssertNil(rig.prompts.startTask)
        XCTAssertNotNil(rig.prompts.expiryTask, "and now the end timer is armed")
        rig.gate.releaseAll()
    }

    func testTheStartTimerShowsNothingForACheckThatWasAnsweredMeanwhile() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm(oneTime: true)
        rig.clock.now = rig.tuesday(6, 59, 0)
        rig.prompts.handleScenePhase(.active)
        await settle { rig.gate.requests.count >= 1 }
        XCTAssertNotNil(rig.prompts.startTask)

        try rig.answer(alarm, ring: rig.tuesday(7), passed: true)
        rig.clock.now = rig.tuesday(7, 0, 0)
        rig.gate.releaseAll()
        await settle { rig.prompts.startTask == nil }

        XCTAssertNil(rig.prompts.startTask, "the timer fired")
        XCTAssertNil(rig.prompts.current)
    }

    // MARK: Other answers and Home sheets (CHK-02)

    func testTheNotificationsImUpActionClosesTheOpenPrompt() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        let wired = rig.services.wakeUpPrompts!
        rig.clock.now = rig.tuesday(7, 5, 30)
        wired.handleScenePhase(.active)
        XCTAssertNotNil(wired.current)

        let delegate = AppDelegate(services: rig.services)
        await delegate.handle(
            NotificationResponseInput(
                actionIdentifier: UserNotificationsCheckNotifier.imUpActionIdentifier,
                payload: rig.payload(alarm, ring: ring)
            )
        )

        XCTAssertNil(wired.current, "the pass that follows the confirmation evaluates the rule")
        XCTAssertEqual(try rig.records().first?.wakeUpCheckPassed, true)
    }

    func testAConfirmationForAnotherCheckLeavesThePromptShowing() async throws {
        let rig = await makeRig()
        let ordered = await addTwoAlarms(rig)
        let wired = rig.services.wakeUpPrompts!
        rig.clock.now = rig.tuesday(7, 5, 30)
        wired.handleScenePhase(.active)
        XCTAssertEqual(wired.current?.check.alarmID, ordered[0].id)

        await rig.services.wakeUpChecks.confirm(rig.payload(ordered[1], ring: rig.tuesday(7)))

        XCTAssertEqual(wired.current?.check.alarmID, ordered[0].id)
    }

    func testAHomeSheetDelaysThePresentationButKeepsThePrompt() async throws {
        let rig = await makeRig()
        await rig.addAlarm()
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        XCTAssertTrue(rig.prompts.isPresentable)

        rig.prompts.setHomeSheetOpen(true)
        XCTAssertFalse(rig.prompts.isPresentable, "the cover waits for the sheet to close")
        XCTAssertNotNil(rig.prompts.current, "the rule still says there is a prompt")

        rig.prompts.setHomeSheetOpen(false)
        XCTAssertTrue(rig.prompts.isPresentable)
    }

    func testACoverBlocksThePresentationButKeepsThePromptUntilItCloses() async throws {
        let rig = await makeRig()
        await rig.addAlarm()
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        XCTAssertTrue(rig.prompts.isPresentable)
        XCTAssertFalse(rig.prompts.coverBlocked)

        // Bedside Mode or the Active Alarm is on screen: the prompt waits (research decision D6).
        rig.prompts.setCoverBlocked(true)
        XCTAssertTrue(rig.prompts.coverBlocked)
        XCTAssertFalse(rig.prompts.isPresentable)
        XCTAssertNotNil(rig.prompts.current, "the rule still says there is a prompt")

        rig.prompts.setCoverBlocked(false)
        XCTAssertFalse(rig.prompts.coverBlocked)
        XCTAssertTrue(rig.prompts.isPresentable, "the prompt appears right after the cover closes")
    }

    func testACoverAndAHomeSheetEachHoldThePromptBack() async throws {
        let rig = await makeRig()
        await rig.addAlarm()
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)

        rig.prompts.setCoverBlocked(true)
        rig.prompts.setHomeSheetOpen(true)
        rig.prompts.setCoverBlocked(false)
        XCTAssertFalse(rig.prompts.isPresentable, "the sheet is still open")

        rig.prompts.setHomeSheetOpen(false)
        XCTAssertTrue(rig.prompts.isPresentable)
    }

    func testACheckWhoseFollowUpRangUnderTheCoverIsGoneWhenTheCoverCloses() async throws {
        let rig = await makeRig()
        await rig.addAlarm(oneTime: true)
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        rig.prompts.setCoverBlocked(true)

        // The cover stayed up past the follow-up alarm at 07:06.
        rig.clock.now = rig.tuesday(7, 6, 30)
        rig.prompts.setCoverBlocked(false)

        XCTAssertNil(rig.prompts.current, "closing the cover asks the rule again")
        XCTAssertFalse(rig.prompts.isPresentable)
    }

    func testAHomeSheetThatIsStillOpenWhenTheFollowUpPassesLeavesNothingToShow() async throws {
        let rig = await makeRig()
        await rig.addAlarm(oneTime: true)
        rig.clock.now = rig.tuesday(7, 5, 30)
        rig.prompts.handleScenePhase(.active)
        rig.prompts.setHomeSheetOpen(true)

        rig.clock.now = rig.tuesday(7, 6, 0)
        rig.prompts.evaluate()
        rig.prompts.setHomeSheetOpen(false)

        XCTAssertNil(rig.prompts.current)
        XCTAssertFalse(rig.prompts.isPresentable)
    }
}

/// A sleeper the test controls. `sleep` records how long it was asked to wait and parks until `releaseAll`.
@MainActor
private final class SleepGate {
    private(set) var requests: [TimeInterval] = []
    private var parked: [CheckedContinuation<Void, Never>] = []

    func sleep(_ seconds: TimeInterval) async {
        requests.append(seconds)
        await withCheckedContinuation { continuation in
            parked.append(continuation)
        }
    }

    func releaseAll() {
        let waiting = parked
        parked = []
        for continuation in waiting { continuation.resume() }
    }
}

// A check is also answerable before its notification is due (user decision 2026-12-19): a person on Do Not
// Disturb may never see the notification.
extension WakeUpPromptCoordinatorTests {
    func testOpeningBirdiBeforeTheNotificationIsDueShowsThePromptAndImUpCancelsTheFollowUp() async throws {
        let rig = await makeRig()
        let alarm = await rig.addAlarm()
        let ring = rig.tuesday(7)
        let check = try XCTUnwrap(rig.checkEntry(alarm, ring: ring))

        rig.clock.now = rig.tuesday(7, 2, 0)
        rig.prompts.handleScenePhase(.active)
        XCTAssertEqual(rig.prompts.current?.check.alarmID, alarm.id, "the notification is not due until 07:05")

        await rig.prompts.confirmCurrent()

        XCTAssertNil(rig.prompts.current)
        XCTAssertEqual(rig.cancelCount(check.alarmKitID), 1, "the follow-up alarm was cancelled")
        XCTAssertEqual(try rig.records().first?.wakeUpCheckPassed, true)
    }
}

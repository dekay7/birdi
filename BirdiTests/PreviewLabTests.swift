import BirdiCore
import BirdiShared
import SwiftData
import UserNotifications
import XCTest

@testable import Birdi

/// The Previews and tests lab (CHK-02, SCHED-03, SCHED-07): what it sends, what it says, and what it keeps.
/// A preview is checked against fakes only; what iOS does with the notification is checked on a device.
@MainActor
final class PreviewLabTests: XCTestCase {
    private struct SendFailure: LocalizedError {
        var errorDescription: String? { "boom" }
    }

    @MainActor
    private struct Rig {
        let lab: DiagnosticsPreviewLab
        let notifier: FakePreviewNotifier
        let defaults: UserDefaults
        let clock: TestClock
        let calendar: Calendar
    }

    private let enUS = Locale(identifier: "en_US")

    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    private func makeRig(
        authorization: NotificationAuthorization = .authorized,
        defaults: UserDefaults? = nil,
        clock: TestClock? = nil
    ) -> Rig {
        var calendar = SchedulerHarness.newCalendar()
        calendar.locale = enUS
        let clock = clock ?? TestClock(calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7, minute: 2))!)
        let defaults = defaults ?? UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let notifier = FakePreviewNotifier(authorization: authorization)
        let lab = DiagnosticsPreviewLab(
            notifier: notifier,
            defaults: defaults,
            now: { clock.now },
            calendar: { calendar },
            locale: enUS
        )
        return Rig(lab: lab, notifier: notifier, defaults: defaults, clock: clock, calendar: calendar)
    }

    // MARK: The test "Are you up?" notification

    func testSendingWithPermissionGrantedSendsExactlyOneTestWithTheBothButtonsCategoryPayload() async throws {
        let rig = makeRig()

        await rig.lab.sendWakeUpCheckPreview()

        XCTAssertEqual(rig.notifier.wakeUpCheckSends.count, 1)
        let sent = try XCTUnwrap(rig.notifier.wakeUpCheckSends.first)
        XCTAssertEqual(sent.delay, 5)
        XCTAssertEqual(sent.id, "birdi.preview.wakeupcheck")
        XCTAssertEqual(sent.title, DiagnosticsPreview.notificationTitle)
        XCTAssertEqual(sent.body, DiagnosticsPreview.notificationBody)
        XCTAssertEqual(sent.payload.alarmID, DiagnosticsPreview.alarmID)
        XCTAssertEqual(rig.lab.notificationStatus, PreviewSendOutcome.sentAfter(seconds: 5).text)
        XCTAssertTrue(rig.notifier.timeZoneSends.isEmpty)
    }

    func testThePreviewPayloadParsesLikeARealOneAndIsRecognizedAsAPreview() async throws {
        let rig = makeRig()
        await rig.lab.sendWakeUpCheckPreview()
        let sent = try XCTUnwrap(rig.notifier.wakeUpCheckSends.first)

        let userInfo = CheckNotification(
            alarmID: sent.payload.alarmID,
            originalFireDate: sent.payload.originalFireDate,
            notifyAt: sent.payload.originalFireDate
        ).userInfo
        let parsed = try XCTUnwrap(WakeUpCheckPayload(userInfo: userInfo))

        XCTAssertEqual(parsed, sent.payload)
        XCTAssertTrue(NotificationResponseInput(actionIdentifier: "IM_UP", payload: parsed).isPreview)
        XCTAssertFalse(sent.id.hasPrefix(CheckNotification.idPrefix), "the next resync would delete it")
    }

    func testSendingWithNotificationsOffOrNotAllowedYetSendsNothingAndAsksForNothing() async {
        let denied = makeRig(authorization: .denied)
        await denied.lab.sendWakeUpCheckPreview()
        XCTAssertTrue(denied.notifier.wakeUpCheckSends.isEmpty)
        XCTAssertEqual(denied.lab.notificationStatus, PreviewSendOutcome.notificationsOff.text)
        XCTAssertEqual(denied.notifier.authorizationReads, 1, "it only read the answer")
        XCTAssertEqual(denied.notifier.state, .denied, "the state is what the person chose")

        let fresh = makeRig(authorization: .notDetermined)
        await fresh.lab.sendWakeUpCheckPreview()
        XCTAssertTrue(fresh.notifier.wakeUpCheckSends.isEmpty)
        XCTAssertEqual(fresh.lab.notificationStatus, PreviewSendOutcome.notificationsNotAllowedYet.text)
        XCTAssertEqual(fresh.notifier.state, .notDetermined, "a preview never asks (D-08)")
    }

    func testANotifierThatThrowsGivesTheFailedText() async {
        let rig = makeRig()
        rig.notifier.failure = SendFailure()

        await rig.lab.sendWakeUpCheckPreview()

        XCTAssertEqual(rig.lab.notificationStatus, "Nothing was sent: boom")
        XCTAssertTrue(rig.notifier.wakeUpCheckSends.isEmpty)
    }

    // MARK: The stored response

    func testAResponseIsStoredWithItsTimeAndANewLabOnTheSameDefaultsShowsIt() {
        let rig = makeRig()
        XCTAssertNil(rig.lab.lastResponse)

        rig.lab.recordResponse(actionIdentifier: UserNotificationsCheckNotifier.notYetActionIdentifier)

        XCTAssertEqual(
            plain(rig.lab.lastResponse ?? ""),
            "At 7:02 AM. You tapped Not yet on the preview notification. Nothing changed."
        )
        let again = makeRig(defaults: rig.defaults, clock: rig.clock)
        XCTAssertEqual(again.lab.lastResponse, rig.lab.lastResponse, "it survives a relaunch")
    }

    func testEachNotificationButtonMapsToItsOwnResult() {
        let rig = makeRig()
        let expected: [(String, PreviewResult)] = [
            (UserNotificationsCheckNotifier.imUpActionIdentifier, .notificationImUp),
            (UserNotificationsCheckNotifier.notYetActionIdentifier, .notificationNotYet),
            (UNNotificationDefaultActionIdentifier, .notificationOpened),
        ]
        for (action, result) in expected {
            rig.lab.recordResponse(actionIdentifier: action)
            XCTAssertTrue(rig.lab.lastResponse?.hasSuffix(result.line) ?? false, action)
        }
    }

    func testAnUnknownActionAndACorruptStoredValueLeaveNoResponse() {
        let rig = makeRig()
        rig.lab.recordResponse(actionIdentifier: "SOMETHING_ELSE")
        rig.lab.recordResponse(actionIdentifier: UNNotificationDismissActionIdentifier)
        XCTAssertNil(rig.lab.lastResponse)
        XCTAssertNil(rig.defaults.object(forKey: DiagnosticsPreviewLab.responseKey))

        let corrupt: [Any] = [
            "not a dictionary",
            ["result": "somethingElse", "at": 1_766_404_800.0] as [String: Any],
            ["result": "promptImUp", "at": 0.0] as [String: Any],
            ["result": "promptImUp"] as [String: Any],
            ["at": 1_766_404_800.0] as [String: Any],
        ]
        for value in corrupt {
            rig.defaults.set(value, forKey: DiagnosticsPreviewLab.responseKey)
            let lab = makeRig(defaults: rig.defaults).lab
            XCTAssertNil(lab.lastResponse, "\(value)")
        }
    }

    func testSendingAgainClearsTheOldResponse() async {
        let rig = makeRig()
        rig.lab.recordResponse(actionIdentifier: UserNotificationsCheckNotifier.imUpActionIdentifier)
        XCTAssertNotNil(rig.lab.lastResponse)

        await rig.lab.sendWakeUpCheckPreview()

        XCTAssertNil(rig.lab.lastResponse)
        XCTAssertNil(rig.defaults.object(forKey: DiagnosticsPreviewLab.responseKey))
    }

    // MARK: The full-screen prompt preview

    func testThePromptAnswersRecordOnlyAResultAndNothingElse() async throws {
        let world = try await makeWorld()
        let before = try snapshot(world)

        world.lab.promptImUpPressed()
        XCTAssertEqual(world.lab.promptResult, PreviewResult.promptImUp.line)
        world.lab.promptNotYetPressed()
        XCTAssertEqual(world.lab.promptResult, PreviewResult.promptNotYet.line)

        XCTAssertNil(world.services.wakeUpPrompts.current, "no preview state enters the real prompt")
        XCTAssertEqual(try snapshot(world), before)
    }

    func testThePromptPreviewUsesTheSampleWords() {
        let rig = makeRig()

        let text = rig.lab.promptText()

        XCTAssertEqual(text.title, "Are you up?")
        XCTAssertEqual(plain(text.detail), "Sample alarm rang at 7:00 AM.")
        XCTAssertEqual(
            plain(text.followUpLine),
            "A follow-up alarm rings at 7:06 AM unless you tell Birdi you are up."
        )
    }

    // MARK: The Time zone changed notification and banner

    func testTheTimeZoneTestSendsOneMarkedNotificationNow() async throws {
        let rig = makeRig()

        await rig.lab.sendTimeZonePreview()

        XCTAssertEqual(rig.notifier.timeZoneSends.count, 1)
        let sent = try XCTUnwrap(rig.notifier.timeZoneSends.first)
        XCTAssertEqual(sent.id, "birdi.preview.timezone")
        XCTAssertEqual(sent.title, "Time zone changed")
        let expected = DiagnosticsPreview.timeZoneNotificationText(now: rig.clock.now, calendar: rig.calendar, locale: enUS)
        XCTAssertEqual(sent.body, expected.body)
        XCTAssertTrue(sent.body.hasPrefix("This is a test. "))
        XCTAssertEqual(rig.lab.timeZoneStatus, PreviewSendOutcome.sentNow.text)
        XCTAssertTrue(rig.notifier.wakeUpCheckSends.isEmpty)
    }

    func testTheTimeZoneTestWithNotificationsOffOrNotAllowedYetOrFailingSaysSo() async {
        let denied = makeRig(authorization: .denied)
        await denied.lab.sendTimeZonePreview()
        XCTAssertTrue(denied.notifier.timeZoneSends.isEmpty)
        XCTAssertEqual(denied.lab.timeZoneStatus, PreviewSendOutcome.notificationsOff.text)

        let fresh = makeRig(authorization: .notDetermined)
        await fresh.lab.sendTimeZonePreview()
        XCTAssertTrue(fresh.notifier.timeZoneSends.isEmpty)
        XCTAssertEqual(fresh.lab.timeZoneStatus, PreviewSendOutcome.notificationsNotAllowedYet.text)
        XCTAssertEqual(fresh.notifier.state, .notDetermined, "a preview never asks")

        let failing = makeRig()
        failing.notifier.failure = SendFailure()
        await failing.lab.sendTimeZonePreview()
        XCTAssertEqual(failing.lab.timeZoneStatus, "Nothing was sent: boom")
    }

    func testTheSampleBannerNeverWritesTheRealNotice() async throws {
        let world = try await makeWorld()

        _ = world.lab.sampleTimeZoneNotice()
        await world.lab.sendTimeZonePreview()

        XCTAssertNil(world.defaults.data(forKey: TimeZoneChangeCoordinator.noticeKey))
        XCTAssertNil(world.services.timeZoneChanges.notice)
        XCTAssertTrue(world.zone.posts.isEmpty, "the real time zone notifier posted nothing")
        XCTAssertEqual(world.zone.postAttempts, 0)
    }

    // MARK: The scheduling banner

    func testTheSevenSampleStatusesAreSevenDifferentMessages() {
        let statuses = DiagnosticsPreview.sampleScheduleStatuses
        XCTAssertEqual(statuses.count, 7)
        XCTAssertEqual(statuses.first, .paused(.storageUnavailable))
        XCTAssertEqual(Set(statuses.map(\.message)).count, 7)
    }

    // MARK: No preview touches real state (T-01-49, T-01-50)

    func testNoPreviewActionOrPreviewResponseChangesAnyRealState() async throws {
        let world = try await makeWorld()
        let before = try snapshot(world)

        await runEveryPreview(world)

        XCTAssertEqual(try snapshot(world), before, "alarms, records, entries, engine, notifiers, notice and prompt")
        XCTAssertNotNil(world.lab.lastResponse, "the previews did run")
    }

    /// Negative control for the test above: a real "I'm up" for the real active check changes the same values,
    /// so the spies can see a real change.
    func testNegativeControlARealImUpChangesWhatThePreviewsLeaveAlone() async throws {
        let world = try await makeWorld()
        let before = try snapshot(world)

        let real = NotificationResponseInput(
            actionIdentifier: UserNotificationsCheckNotifier.imUpActionIdentifier,
            payload: WakeUpCheckPayload(alarmID: world.alarm.id, originalFireDate: world.ring)
        )
        await world.delegate.handle(real)

        let after = try snapshot(world)
        XCTAssertNotEqual(after, before)
        XCTAssertTrue(after.cancelled.contains(world.checkID), "the check alarm was cancelled")
        XCTAssertEqual(after.recordCount, before.recordCount + 1, "a record was written")
        XCTAssertNil(world.lab.lastResponse)
    }

    func testThePreviewPayloadNeverReachesTheRealConfirm() async throws {
        let world = try await makeWorld()
        let before = try snapshot(world)

        let payload = WakeUpCheckPayload(alarmID: DiagnosticsPreview.alarmID, originalFireDate: world.ring)
        for action in [
            UserNotificationsCheckNotifier.imUpActionIdentifier,
            UserNotificationsCheckNotifier.notYetActionIdentifier,
            UNNotificationDefaultActionIdentifier,
        ] {
            await world.delegate.handle(NotificationResponseInput(actionIdentifier: action, payload: payload))
        }

        let after = try snapshot(world)
        XCTAssertEqual(after.recordCount, before.recordCount)
        XCTAssertEqual(after.cancelled, before.cancelled)
    }

    // MARK: Rigs

    /// The whole services graph over fakes the test keeps, with one real alarm that has its Wake-Up Check on and
    /// a clock at 07:05 on the Tuesday it rings, so a real check is active.
    @MainActor
    private struct World {
        let services: AppServices
        let engine: FakeAlarmEngine
        let checks: FakeWakeUpCheckNotifier
        let zone: FakeTimeZoneNoticeNotifier
        let previews: FakePreviewNotifier
        let defaults: UserDefaults
        let delegate: AppDelegate
        let alarm: WakeAlarm
        let ring: Date
        let checkID: UUID

        var lab: DiagnosticsPreviewLab { services.previewLab }
    }

    private func makeWorld() async throws -> World {
        var calendar = SchedulerHarness.newCalendar()
        calendar.locale = enUS
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let clock = TestClock(start)
        let engine = FakeAlarmEngine(authorization: .authorized)
        let checks = FakeWakeUpCheckNotifier(authorization: .authorized)
        let zone = FakeTimeZoneNoticeNotifier()
        let previews = FakePreviewNotifier()
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: defaults,
            isPad: false,
            wakeUpNotifier: checks,
            timeZoneNotifier: zone,
            previewNotifier: previews,
            now: { clock.now },
            calendar: { calendar }
        )
        await services.wakeUpChecks.refreshAuthorization()

        var draft = AlarmDraft.newAlarm()
        draft.wakeUpCheckEnabled = true
        let alarm = await services.library.create(draft)

        let ring = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7))!
        let entries = services.scheduler.scheduledEntries()
        let primary = try XCTUnwrap(entries.first { $0.occurrence.kind == .primary && $0.occurrence.fireDate == ring })
        let check = try XCTUnwrap(
            entries.first { $0.occurrence.kind == .wakeUpCheck && $0.occurrence.originalFireDate == ring }
        )
        clock.now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 7, minute: 5))!
        await engine.cancel(id: primary.alarmKitID)

        return World(
            services: services,
            engine: engine,
            checks: checks,
            zone: zone,
            previews: previews,
            defaults: defaults,
            delegate: AppDelegate(services: services),
            alarm: alarm,
            ring: ring,
            checkID: check.alarmKitID
        )
    }

    /// Everything a real answer, a real schedule or a real notice would change.
    private struct Snapshot: Equatable {
        var cancelled: [UUID]
        var scheduleCalls: Int
        var scheduledIDs: Set<UUID>
        var entries: [ScheduledOccurrence]
        var passes: Int
        var alarmCount: Int
        var recordCount: Int
        var checkAdds: Int
        var checkRemoves: [Set<String>]
        var checkNotifications: [String: CheckNotification]
        var zonePosts: [FakeTimeZoneNoticeNotifier.Post]
        var zoneAttempts: Int
        var storedZone: String?
        var storedNotice: Data?
        var noticeShowing: Bool
        var promptShowing: Bool
    }

    private func snapshot(_ world: World) throws -> Snapshot {
        let context = world.services.container.mainContext
        return Snapshot(
            cancelled: world.engine.cancelledIDs,
            scheduleCalls: world.engine.scheduleCallCount,
            scheduledIDs: Set(world.engine.scheduled.keys),
            entries: world.services.scheduler.scheduledEntries(),
            passes: world.services.scheduler.passCount,
            alarmCount: try context.fetchCount(FetchDescriptor<WakeAlarm>()),
            recordCount: try context.fetchCount(FetchDescriptor<WakeRecord>()),
            checkAdds: world.checks.addCount,
            checkRemoves: world.checks.removeCalls,
            checkNotifications: world.checks.notifications,
            zonePosts: world.zone.posts,
            zoneAttempts: world.zone.postAttempts,
            storedZone: world.defaults.string(forKey: TimeZoneChangeCoordinator.lastSeenZoneKey),
            storedNotice: world.defaults.data(forKey: TimeZoneChangeCoordinator.noticeKey),
            noticeShowing: world.services.timeZoneChanges.notice != nil,
            promptShowing: world.services.wakeUpPrompts.current != nil
        )
    }

    /// Every preview action, and the three responses to a preview notification through the delegate.
    private func runEveryPreview(_ world: World) async {
        let lab = world.lab
        lab.promptImUpPressed()
        lab.promptNotYetPressed()
        _ = lab.promptText()
        await lab.sendWakeUpCheckPreview()
        await lab.sendTimeZonePreview()
        _ = lab.sampleTimeZoneNotice()
        for status in DiagnosticsPreview.sampleScheduleStatuses { _ = status.message }
        let payload = WakeUpCheckPayload(alarmID: DiagnosticsPreview.alarmID, originalFireDate: world.ring)
        for action in [
            UserNotificationsCheckNotifier.imUpActionIdentifier,
            UserNotificationsCheckNotifier.notYetActionIdentifier,
            UNNotificationDefaultActionIdentifier,
        ] {
            await world.delegate.handle(NotificationResponseInput(actionIdentifier: action, payload: payload))
        }
    }
}

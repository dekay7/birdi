import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// The Wake-Up Check (CHK-01, CHK-02) on the fake AlarmKit engine and the fake notifier. The clock starts
/// Monday 2026-12-21 12:00 in New York, so a one-time alarm at 07:00 first rings on Tuesday the 22nd.
@MainActor
final class WakeUpCheckTests: XCTestCase {
    private struct NotifierFailure: Error {}

    @MainActor
    private struct Rig {
        let services: AppServices
        let engine: FakeAlarmEngine
        let notifier: FakeWakeUpCheckNotifier
        let clock: TestClock
        let calendar: Calendar
        let defaults: UserDefaults

        var coordinator: WakeUpCheckCoordinator { services.wakeUpChecks }

        func date(day: Int, hour: Int, minute: Int = 0, second: Int = 0) -> Date {
            calendar.date(
                from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second)
            )!
        }

        /// The check alarms the fake engine holds, soonest first.
        var checkRequests: [EngineAlarmRequest] {
            engine.scheduled.values.filter { $0.title == "Wake-Up Check" }.sorted { $0.fireDate < $1.fireDate }
        }

        /// The primary alarms the fake engine holds, soonest first.
        var primaryRequests: [EngineAlarmRequest] {
            engine.scheduled.values.filter { $0.title != "Wake-Up Check" }.sorted { $0.fireDate < $1.fireDate }
        }

        func records() throws -> [WakeRecord] {
            try services.container.mainContext.fetch(FetchDescriptor<WakeRecord>())
        }
    }

    private func makeRig(authorization: NotificationAuthorization = .authorized) -> Rig {
        var calendar = SchedulerHarness.newCalendar()
        calendar.locale = Locale(identifier: "en_US")
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let clock = TestClock(start)
        let engine = FakeAlarmEngine(authorization: .authorized)
        let notifier = FakeWakeUpCheckNotifier(authorization: authorization)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: defaults,
            isPad: false,
            wakeUpNotifier: notifier,
            now: { clock.now },
            calendar: { calendar }
        )
        return Rig(
            services: services,
            engine: engine,
            notifier: notifier,
            clock: clock,
            calendar: calendar,
            defaults: defaults
        )
    }

    /// A one-time alarm at 07:00 with the Wake-Up Check on.
    private func checkDraft(delay: Int = 5, enabled: Bool = true) -> AlarmDraft {
        var draft = AlarmDraft.newAlarm()
        draft.repeatDays = []
        draft.wakeUpCheckEnabled = enabled
        draft.wakeUpCheckDelayMinutes = delay
        return draft
    }

    // MARK: Tracer (CHK-02)

    func testTracerACheckAlarmAndItsNotificationAreScheduledTogether() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()

        let alarm = await rig.services.library.create(checkDraft(delay: 5))

        let ring = rig.date(day: 22, hour: 7)
        // The primary rings at 07:00 and the check alarm 6 minutes later (5 minute delay plus 60 seconds).
        XCTAssertEqual(rig.primaryRequests.map(\.fireDate), [ring])
        XCTAssertEqual(rig.checkRequests.map(\.fireDate), [ring.addingTimeInterval(360)])

        // The notification is the original time plus the delay, 60 seconds before the alarm.
        let id = CheckNotification.id(alarmID: alarm.id, originalFireDate: ring)
        XCTAssertEqual(rig.notifier.notifications.count, 1)
        let notification = try XCTUnwrap(rig.notifier.notifications[id])
        XCTAssertEqual(notification.notifyAt, ring.addingTimeInterval(300))
        XCTAssertEqual(notification.alarmID, alarm.id)
        XCTAssertEqual(notification.originalFireDate, ring)
        XCTAssertTrue(id.hasPrefix("wakeupcheck.\(alarm.id.uuidString)."))
        XCTAssertTrue(id.hasSuffix(".\(Int(ring.timeIntervalSince1970))"))
    }

    func testTheDelayPickerValueSetsTheNotificationTime() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()

        await rig.services.library.create(checkDraft(delay: 15))

        let ring = rig.date(day: 22, hour: 7)
        XCTAssertEqual(rig.checkRequests.map(\.fireDate), [ring.addingTimeInterval(15 * 60 + 60)])
        XCTAssertEqual(rig.notifier.notifications.values.map(\.notifyAt), [ring.addingTimeInterval(15 * 60)])
    }

    func testASecondResyncAddsAndRemovesNoNotifications() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        await rig.services.library.create(checkDraft())
        XCTAssertEqual(rig.notifier.addCount, 1)

        await rig.services.scheduler.resyncAll(reason: .foreground)
        await rig.services.scheduler.resyncAll(reason: .alarmEvent)

        XCTAssertEqual(rig.notifier.addCount, 1, "no second add for a check that already has its notification")
        XCTAssertTrue(rig.notifier.removeCalls.isEmpty)
        XCTAssertEqual(rig.notifier.notifications.count, 1)
        XCTAssertEqual(rig.checkRequests.count, 1)
    }

    func testSyncingTheSameEntriesTwiceAddsAndRemovesNothing() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        await rig.services.library.create(checkDraft())
        let entries = rig.services.scheduler.scheduledEntries()

        await rig.coordinator.sync(entries: entries)
        await rig.coordinator.sync(entries: entries)

        XCTAssertEqual(rig.notifier.addCount, 1)
        XCTAssertTrue(rig.notifier.removeCalls.isEmpty)
    }

    func testTurningTheCheckOffRemovesTheNotificationAndTheCheckAlarm() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        let alarm = await rig.services.library.create(checkDraft())
        XCTAssertEqual(rig.notifier.notifications.count, 1)

        await rig.services.library.update(alarm, with: checkDraft(enabled: false))

        XCTAssertTrue(rig.notifier.notifications.isEmpty)
        XCTAssertTrue(rig.checkRequests.isEmpty)
        XCTAssertEqual(rig.primaryRequests.count, 1, "the primary alarm stays")
    }

    func testDeletingTheAlarmRemovesItsNotification() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        let alarm = await rig.services.library.create(checkDraft())

        await rig.services.library.delete(alarm)

        XCTAssertTrue(rig.notifier.notifications.isEmpty)
        XCTAssertTrue(rig.engine.scheduled.isEmpty)
    }

    func testTurningTheCheckOnLaterAddsThePair() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        let alarm = await rig.services.library.create(checkDraft(enabled: false))
        XCTAssertTrue(rig.notifier.notifications.isEmpty)

        await rig.services.library.update(alarm, with: checkDraft(enabled: true))

        XCTAssertEqual(rig.notifier.notifications.count, 1)
        XCTAssertEqual(rig.checkRequests.count, 1)
    }

    // MARK: Denied notifications (D-08, T-01-27)

    func testDeniedNotificationsScheduleNoCheckAndKeepThePrimary() async throws {
        let rig = makeRig(authorization: .denied)
        await rig.coordinator.refreshAuthorization()

        XCTAssertFalse(rig.services.scheduler.includeWakeUpChecks)
        XCTAssertEqual(rig.coordinator.authorization, .denied)

        await rig.services.library.create(checkDraft())

        XCTAssertEqual(rig.primaryRequests.count, 1)
        XCTAssertTrue(rig.checkRequests.isEmpty)
        XCTAssertTrue(rig.notifier.notifications.isEmpty)
        XCTAssertEqual(rig.notifier.addCount, 0)
    }

    func testRevokingNotificationsCancelsTheCheckOnTheNextRefreshAndResync() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        await rig.services.library.create(checkDraft())
        XCTAssertEqual(rig.checkRequests.count, 1)

        // The user turns notifications off in iOS Settings and comes back.
        rig.notifier.state = .denied
        await rig.coordinator.refreshAuthorization()
        await rig.services.scheduler.resyncAll(reason: .foreground)

        XCTAssertTrue(rig.checkRequests.isEmpty)
        XCTAssertTrue(rig.notifier.notifications.isEmpty)
        XCTAssertEqual(rig.primaryRequests.count, 1)
    }

    func testNotDeterminedSchedulesNoCheckUntilThePermissionIsGranted() async throws {
        let rig = makeRig(authorization: .notDetermined)
        await rig.coordinator.refreshAuthorization()
        XCTAssertFalse(rig.services.scheduler.includeWakeUpChecks)

        await rig.services.library.create(checkDraft())
        XCTAssertTrue(rig.checkRequests.isEmpty)

        let answer = await rig.coordinator.requestAuthorization()
        XCTAssertEqual(answer, .authorized)
        XCTAssertTrue(rig.services.scheduler.includeWakeUpChecks)
        await rig.services.scheduler.resyncAll(reason: .settingsChange)

        XCTAssertEqual(rig.checkRequests.count, 1)
        XCTAssertEqual(rig.notifier.notifications.count, 1)
        XCTAssertEqual(rig.notifier.requestCount, 1)
    }

    func testAskingAgainAfterTheAnswerDoesNotPromptTwice() async throws {
        let rig = makeRig(authorization: .notDetermined)
        rig.notifier.answerOnRequest = .denied

        let first = await rig.coordinator.requestAuthorization()
        let second = await rig.coordinator.requestAuthorization()

        XCTAssertEqual(first, .denied)
        XCTAssertEqual(second, .denied)
        XCTAssertEqual(rig.notifier.requestCount, 1)
        XCTAssertFalse(rig.services.scheduler.includeWakeUpChecks)
    }

    // MARK: Pairing (Pitfall 8)

    func testWhenTheNotificationCannotBeAddedTheCheckAlarmIsCancelledAndThePrimaryStays() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        rig.notifier.addFailure = NotifierFailure()

        await rig.services.library.create(checkDraft())

        XCTAssertTrue(rig.checkRequests.isEmpty, "no check alarm without its notification")
        XCTAssertTrue(rig.notifier.notifications.isEmpty)
        XCTAssertEqual(rig.primaryRequests.count, 1)
        XCTAssertEqual(rig.coordinator.failedAddCount, 1)
    }

    func testThePairIsRestoredByTheNextResyncOnceTheNotifierWorks() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        rig.notifier.addFailure = NotifierFailure()
        await rig.services.library.create(checkDraft())
        XCTAssertTrue(rig.checkRequests.isEmpty)

        rig.notifier.addFailure = nil
        await rig.services.scheduler.resyncAll(reason: .foreground)

        XCTAssertEqual(rig.checkRequests.count, 1)
        XCTAssertEqual(rig.notifier.notifications.count, 1)
    }

    func testAShownNotificationIsNotAddedAgainBeforeItsAlarmRings() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        await rig.services.library.create(checkDraft(delay: 5))
        let id = try XCTUnwrap(rig.notifier.notifications.keys.first)

        // 07:05:10: the notification was shown 10 seconds ago and the alarm rings in 20 seconds.
        rig.clock.now = rig.date(day: 22, hour: 7, minute: 5, second: 10)
        rig.notifier.markDelivered(id)
        await rig.coordinator.sync(entries: rig.services.scheduler.scheduledEntries())

        XCTAssertEqual(rig.notifier.addCount, 1, "showing it a second time would be a second prompt")
        XCTAssertTrue(rig.notifier.notifications.isEmpty)
    }

    func testAStrayPendingCheckNotificationIsRemoved() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        let stray = CheckNotification(
            alarmID: UUID(),
            originalFireDate: rig.date(day: 23, hour: 7),
            notifyAt: rig.date(day: 23, hour: 7, minute: 5)
        )
        try await rig.notifier.add(stray)

        await rig.coordinator.sync(entries: [])

        XCTAssertTrue(rig.notifier.notifications.isEmpty)
        XCTAssertEqual(rig.notifier.removeCalls, [[stray.id]])
    }

    func testRepeatingAlarmGetsOneNotificationPerOccurrenceWithinTheCaps() async throws {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        var draft = AlarmDraft.newAlarm()
        draft.wakeUpCheckEnabled = true

        await rig.services.library.create(draft)

        // Monday to Friday over the 14 day window is 10 primaries and 10 checks.
        XCTAssertEqual(rig.primaryRequests.count, 10)
        XCTAssertEqual(rig.checkRequests.count, 10)
        XCTAssertEqual(rig.notifier.notifications.count, 10)
        for request in rig.checkRequests {
            let notifyAt = request.fireDate.addingTimeInterval(-60)
            XCTAssertTrue(rig.notifier.notifications.values.contains { $0.notifyAt == notifyAt })
        }
    }

    // MARK: Confirm (CHK-02, T-01-26)

    /// A repeating weekday alarm at 07:00 with the check on, created at Monday 12:00. Its first ring is
    /// Tuesday 07:00, and the clock then moves to 07:05 with the primary stopped and the notification shown.
    @MainActor
    private struct Morning {
        let rig: Rig
        let alarm: WakeAlarm
        let ring: Date
        let primary: ScheduledOccurrence
        let check: ScheduledOccurrence

        var checkID: UUID { check.alarmKitID }
        var userInfo: [AnyHashable: Any] {
            CheckNotification(alarmID: alarm.id, originalFireDate: ring, notifyAt: ring.addingTimeInterval(300)).userInfo
        }
        var checkFireDate: Date { ring.addingTimeInterval(360) }
    }

    private func makeMorning() async throws -> Morning {
        let rig = makeRig()
        await rig.coordinator.refreshAuthorization()
        var draft = AlarmDraft.newAlarm()
        draft.wakeUpCheckEnabled = true
        let alarm = await rig.services.library.create(draft)

        let ring = rig.date(day: 22, hour: 7)
        let entries = rig.services.scheduler.scheduledEntries()
        let primary = try XCTUnwrap(entries.first { $0.occurrence.kind == .primary && $0.occurrence.fireDate == ring })
        let check = try XCTUnwrap(entries.first { $0.occurrence.kind == .wakeUpCheck && $0.occurrence.originalFireDate == ring })
        return Morning(rig: rig, alarm: alarm, ring: ring, primary: primary, check: check)
    }

    /// 07:05: the alarm rang and was stopped, and the "Are you up?" notification has been shown.
    private func ringAndShowTheCheck(_ m: Morning) async {
        m.rig.clock.now = m.rig.date(day: 22, hour: 7, minute: 5)
        await m.rig.engine.cancel(id: m.primary.alarmKitID)
        let id = CheckNotification.id(alarmID: m.alarm.id, originalFireDate: m.ring)
        m.rig.notifier.markDelivered(id)
    }

    private func cancelCount(_ m: Morning, of id: UUID) -> Int {
        m.rig.engine.cancelledIDs.filter { $0 == id }.count
    }

    func testConfirmCancelsTheCheckAlarmAndRecordsThePassOnce() async throws {
        let m = try await makeMorning()
        await ringAndShowTheCheck(m)

        await m.rig.coordinator.confirm(userInfo: m.userInfo)

        XCTAssertEqual(cancelCount(m, of: m.checkID), 1)
        XCTAssertFalse(m.rig.checkRequests.contains { $0.fireDate == m.checkFireDate })
        let records = try m.rig.records()
        XCTAssertEqual(records.count, 1, "the pass and the confirmation share one record")
        XCTAssertEqual(records.first?.alarmID, m.alarm.id)
        XCTAssertEqual(records.first?.scheduledTime, m.ring)
        XCTAssertEqual(records.first?.wakeUpCheckPassed, true)
    }

    func testAFollowingResyncDoesNotScheduleTheCheckAgain() async throws {
        let m = try await makeMorning()
        await ringAndShowTheCheck(m)
        await m.rig.coordinator.confirm(userInfo: m.userInfo)

        await m.rig.services.scheduler.resyncAll(reason: .foreground)
        await m.rig.services.scheduler.resyncAll(reason: .alarmEvent)

        XCTAssertFalse(m.rig.checkRequests.contains { $0.fireDate == m.checkFireDate })
        XCTAssertFalse(
            m.rig.services.scheduler.scheduledEntries().contains {
                $0.occurrence.kind == .wakeUpCheck && $0.occurrence.originalFireDate == m.ring
            }
        )
        XCTAssertFalse(m.rig.notifier.notifications.keys.contains(CheckNotification.id(alarmID: m.alarm.id, originalFireDate: m.ring)))
        XCTAssertEqual(try m.rig.records().first?.wakeUpCheckPassed, true)
        XCTAssertFalse(m.rig.checkRequests.isEmpty, "later mornings keep their checks")
    }

    func testConfirmingTheSameCheckTwiceCancelsOnceAndKeepsOneRecord() async throws {
        let m = try await makeMorning()
        await ringAndShowTheCheck(m)

        await m.rig.coordinator.confirm(userInfo: m.userInfo)
        await m.rig.coordinator.confirm(userInfo: m.userInfo)

        XCTAssertEqual(cancelCount(m, of: m.checkID), 1)
        let records = try m.rig.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.wakeUpCheckPassed, true)
    }

    func testTwoConfirmationsStartedTogetherCancelOnce() async throws {
        let m = try await makeMorning()
        await ringAndShowTheCheck(m)

        let coordinator = m.rig.coordinator
        let payload = WakeUpCheckPayload(alarmID: m.alarm.id, originalFireDate: m.ring)
        let first = Task { await coordinator.confirm(payload) }
        let second = Task { await coordinator.confirm(payload) }
        await first.value
        await second.value

        XCTAssertEqual(cancelCount(m, of: m.checkID), 1)
        XCTAssertEqual(try m.rig.records().count, 1)
    }

    func testConfirmAfterTheCheckWasMarkedFailedChangesNothing() async throws {
        let m = try await makeMorning()
        await ringAndShowTheCheck(m)
        // The check alarm rang unanswered and the recorder stored the failure.
        let row = WakeRecord(
            alarmID: m.alarm.id,
            scheduledTime: m.ring,
            dismissedTime: m.ring.addingTimeInterval(60),
            dismissedEarly: false
        )
        row.wakeUpCheckPassed = false
        m.rig.services.container.mainContext.insert(row)
        try m.rig.services.container.mainContext.save()

        await m.rig.coordinator.confirm(userInfo: m.userInfo)

        XCTAssertEqual(try m.rig.records().count, 1)
        XCTAssertEqual(try m.rig.records().first?.wakeUpCheckPassed, false, "the check runs once only")
        XCTAssertEqual(cancelCount(m, of: m.checkID), 0)
    }

    func testConfirmOnAnEarlyDismissedRecordSetsPassedOnThatRecord() async throws {
        let m = try await makeMorning()
        // I'm Up was used before the alarm: a record exists with dismissedEarly and no check answer yet.
        m.rig.services.container.mainContext.insert(
            WakeRecord(alarmID: m.alarm.id, scheduledTime: m.ring, dismissedTime: m.ring.addingTimeInterval(-600), dismissedEarly: true)
        )
        try m.rig.services.container.mainContext.save()
        await ringAndShowTheCheck(m)

        await m.rig.coordinator.confirm(userInfo: m.userInfo)

        let records = try m.rig.records()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.wakeUpCheckPassed, true)
        XCTAssertEqual(records.first?.dismissedEarly, true)
    }

    func testMalformedUserInfoIsIgnored() async throws {
        let m = try await makeMorning()
        await ringAndShowTheCheck(m)
        let cancelledBefore = m.rig.engine.cancelledIDs
        let checksBefore = m.rig.checkRequests.count
        let good = m.alarm.id.uuidString

        let bad: [[AnyHashable: Any]] = [
            [:],
            ["alarmID": good],
            ["originalFireDate": m.ring.timeIntervalSince1970],
            ["alarmID": "not-a-uuid", "originalFireDate": m.ring.timeIntervalSince1970],
            ["alarmID": 42, "originalFireDate": m.ring.timeIntervalSince1970],
            ["alarmID": good, "originalFireDate": "tomorrow"],
            ["alarmID": good, "originalFireDate": Double.nan],
            ["alarmID": good, "originalFireDate": Double.infinity],
            ["alarmID": good, "originalFireDate": -5.0],
        ]
        for userInfo in bad {
            await m.rig.coordinator.confirm(userInfo: userInfo)
        }

        XCTAssertEqual(m.rig.engine.cancelledIDs, cancelledBefore)
        XCTAssertEqual(m.rig.checkRequests.count, checksBefore)
        XCTAssertTrue(try m.rig.records().isEmpty)
    }

    func testAPayloadForAnAlarmBirdiDoesNotHaveIsIgnored() async throws {
        let m = try await makeMorning()
        await ringAndShowTheCheck(m)
        let forged = CheckNotification(
            alarmID: UUID(),
            originalFireDate: m.ring,
            notifyAt: m.ring.addingTimeInterval(300)
        )

        await m.rig.coordinator.confirm(userInfo: forged.userInfo)

        XCTAssertEqual(cancelCount(m, of: m.checkID), 0)
        XCTAssertTrue(try m.rig.records().isEmpty)
    }

    func testAStaleNotificationForAnOccurrenceBirdiNeverScheduledIsIgnored() async throws {
        let m = try await makeMorning()
        let cancelledBefore = m.rig.engine.cancelledIDs
        let stale = CheckNotification(
            alarmID: m.alarm.id,
            originalFireDate: m.ring.addingTimeInterval(-86_400 * 30),
            notifyAt: m.ring.addingTimeInterval(-86_400 * 30 + 300)
        )

        await m.rig.coordinator.confirm(userInfo: stale.userInfo)

        XCTAssertTrue(try m.rig.records().isEmpty)
        XCTAssertEqual(m.rig.engine.cancelledIDs, cancelledBefore)
    }

    func testAnAlarmKitIDInThePayloadIsNeverUsed() async throws {
        let m = try await makeMorning()
        var userInfo = m.userInfo
        // A payload that tries to name the primary alarm's AlarmKit ID.
        userInfo["alarmKitID"] = m.primary.alarmKitID.uuidString
        userInfo["alarmKitIDs"] = [m.primary.alarmKitID.uuidString]

        await m.rig.coordinator.confirm(userInfo: userInfo)

        XCTAssertEqual(cancelCount(m, of: m.primary.alarmKitID), 0)
        XCTAssertNotNil(m.rig.engine.scheduled[m.primary.alarmKitID], "the primary alarm still rings")
        XCTAssertEqual(cancelCount(m, of: m.checkID), 1, "only the check alarm found in the store is cancelled")
    }

    func testAConfirmationDuringAResyncIsAppliedAndTheCheckStaysGone() async throws {
        let m = try await makeMorning()
        // New data the next pass has to schedule, so the pass takes several turns of the main actor.
        var other = AlarmDraft.newAlarm()
        other.repeatDays = []
        other.hour = 8
        other.wakeUpCheckEnabled = true
        let otherAlarm = WakeAlarm(draft: other.validated())
        m.rig.services.container.mainContext.insert(otherAlarm)
        try m.rig.services.container.mainContext.save()

        let scheduler = m.rig.services.scheduler
        let resync = Task { await scheduler.resyncAll(reason: .edit) }
        await m.rig.coordinator.confirm(userInfo: m.userInfo)
        await resync.value

        XCTAssertFalse(m.rig.checkRequests.contains { $0.fireDate == m.checkFireDate })
        XCTAssertEqual(try m.rig.records().first?.wakeUpCheckPassed, true)
        XCTAssertFalse(m.rig.notifier.notifications.keys.contains(CheckNotification.id(alarmID: m.alarm.id, originalFireDate: m.ring)))
        // The other alarm's pair was scheduled by the same pass.
        let otherRing = m.rig.date(day: 22, hour: 8)
        XCTAssertTrue(m.rig.checkRequests.contains { $0.fireDate == otherRing.addingTimeInterval(360) })
        XCTAssertTrue(
            m.rig.notifier.notifications.keys.contains(CheckNotification.id(alarmID: otherAlarm.id, originalFireDate: otherRing))
        )
    }

    func testConfirmReadsThePermissionBeforeItsResyncSoOtherChecksSurvive() async throws {
        let m = try await makeMorning()
        await ringAndShowTheCheck(m)
        // A fresh launch for the tap: nothing has read the permission yet.
        m.rig.services.scheduler.includeWakeUpChecks = false

        await m.rig.coordinator.confirm(userInfo: m.userInfo)

        XCTAssertTrue(m.rig.services.scheduler.includeWakeUpChecks)
        XCTAssertFalse(m.rig.checkRequests.isEmpty, "the other mornings keep their check alarms")
    }

    // MARK: Denied-notifications notices (CHK-01)

    /// Notifications denied, one alarm with the check on, and a record for this morning's 07:00 ring.
    private func makeDeniedRig(recordHoursAgo hours: Double = 5, checkOn: Bool = true) async throws -> (Rig, WakeAlarm, Date) {
        let rig = makeRig(authorization: .denied)
        await rig.coordinator.refreshAuthorization()
        var draft = AlarmDraft.newAlarm()
        draft.wakeUpCheckEnabled = checkOn
        let alarm = await rig.services.library.create(draft)
        // The clock is Monday 12:00, so 5 hours ago is Monday 07:00.
        let ring = rig.clock.now.addingTimeInterval(-hours * 3600)
        rig.services.container.mainContext.insert(
            WakeRecord(alarmID: alarm.id, scheduledTime: ring, dismissedTime: ring.addingTimeInterval(60), dismissedEarly: false)
        )
        try rig.services.container.mainContext.save()
        return (rig, alarm, ring)
    }

    func testADeniedCheckProducesOneNoticeWithTheAlarmTime() async throws {
        let (rig, alarm, ring) = try await makeDeniedRig()

        let notices = rig.coordinator.pendingNotices()

        XCTAssertEqual(notices.count, 1)
        let notice = try XCTUnwrap(notices.first)
        XCTAssertEqual(notice.alarmID, alarm.id)
        XCTAssertEqual(notice.originalFireDate, ring)
        XCTAssertTrue(notice.text.hasPrefix("Your Wake-Up Check after the "), notice.text)
        XCTAssertTrue(notice.text.contains("7:00"), notice.text)
        XCTAssertTrue(notice.text.hasSuffix(" alarm did not run because notifications are off."), notice.text)
    }

    func testNoNoticeWhileNotificationsAreAllowed() async throws {
        let (rig, _, _) = try await makeDeniedRig()
        rig.notifier.state = .authorized
        await rig.coordinator.refreshAuthorization()

        XCTAssertTrue(rig.coordinator.pendingNotices().isEmpty)
    }

    func testNoNoticeWhenTheCheckWasAnsweredOrFailedOrNeverOn() async throws {
        // Answered: passed is true.
        let (answered, _, _) = try await makeDeniedRig()
        try answered.records().first?.wakeUpCheckPassed = true
        XCTAssertTrue(answered.coordinator.pendingNotices().isEmpty)

        // The check alarm rang unanswered: the failure is recorded, not a notice.
        let (failed, _, _) = try await makeDeniedRig()
        try failed.records().first?.wakeUpCheckPassed = false
        XCTAssertTrue(failed.coordinator.pendingNotices().isEmpty)

        // The alarm does not have the check on.
        let (off, _, _) = try await makeDeniedRig(checkOn: false)
        XCTAssertTrue(off.coordinator.pendingNotices().isEmpty)
    }

    func testNoNoticeForARecordOlderThanADayOrInTheFuture() async throws {
        let (old, _, _) = try await makeDeniedRig(recordHoursAgo: 25)
        XCTAssertTrue(old.coordinator.pendingNotices().isEmpty)

        let (recent, _, _) = try await makeDeniedRig(recordHoursAgo: 23)
        XCTAssertEqual(recent.coordinator.pendingNotices().count, 1)

        let (future, _, _) = try await makeDeniedRig(recordHoursAgo: -2)
        XCTAssertTrue(future.coordinator.pendingNotices().isEmpty)
    }

    func testDismissingANoticeHidesItAndSurvivesARelaunch() async throws {
        let (rig, _, _) = try await makeDeniedRig()
        let notice = try XCTUnwrap(rig.coordinator.pendingNotices().first)

        rig.coordinator.dismissNotice(notice)
        XCTAssertTrue(rig.coordinator.pendingNotices().isEmpty)
        XCTAssertEqual(rig.defaults.stringArray(forKey: "birdi.dismissedCheckNotices.v1"), [notice.id])

        // A new coordinator on the same defaults, as after a relaunch.
        let again = WakeUpCheckCoordinator(
            services: rig.services,
            notifier: FakeWakeUpCheckNotifier(authorization: .denied),
            defaults: rig.defaults
        )
        await again.refreshAuthorization()
        XCTAssertTrue(again.pendingNotices().isEmpty)
        XCTAssertEqual(again.dismissedNoticeKeys, [notice.id])
    }

    func testOnlyTheNewestFiftyDismissalsAreKept() async throws {
        let rig = makeRig()
        let base = rig.clock.now
        let notices = (0..<55).map { index in
            WakeUpCheckNotice(alarmID: UUID(), originalFireDate: base.addingTimeInterval(Double(index) * 60), text: "n\(index)")
        }

        for notice in notices { rig.coordinator.dismissNotice(notice) }
        rig.coordinator.dismissNotice(notices[54])

        let stored = try XCTUnwrap(rig.defaults.stringArray(forKey: "birdi.dismissedCheckNotices.v1"))
        XCTAssertEqual(stored.count, 50)
        XCTAssertEqual(stored, notices.suffix(50).map(\.id), "the oldest five were dropped, a repeat adds nothing")
    }

    func testANoticeReturnsNoneForAnUnrelatedRecordedAlarm() async throws {
        let (rig, _, ring) = try await makeDeniedRig()
        // A record for an alarm that no longer exists.
        rig.services.container.mainContext.insert(
            WakeRecord(alarmID: UUID(), scheduledTime: ring.addingTimeInterval(60), dismissedTime: ring, dismissedEarly: false)
        )
        try rig.services.container.mainContext.save()

        XCTAssertEqual(rig.coordinator.pendingNotices().count, 1)
    }

    // MARK: Plain values

    func testTheNotificationIdentifiersAreWhatTheDelegateExpects() {
        XCTAssertEqual(UserNotificationsCheckNotifier.categoryIdentifier, "WAKE_UP_CHECK")
        XCTAssertEqual(UserNotificationsCheckNotifier.imUpActionIdentifier, "IM_UP")
        XCTAssertEqual(UserNotificationsCheckNotifier.notYetActionIdentifier, "NOT_YET")

        let category = UserNotificationsCheckNotifier.category
        XCTAssertEqual(category.identifier, "WAKE_UP_CHECK")
        XCTAssertEqual(category.actions.map(\.identifier), ["IM_UP", "NOT_YET"])
        XCTAssertEqual(category.actions.map(\.title), [WakeUpPromptText.confirmTitle, WakeUpPromptText.declineTitle])
        XCTAssertEqual(category.actions.map(\.title), ["I'm up", "Not yet"])
        for action in category.actions {
            XCTAssertFalse(action.options.contains(.foreground), "\(action.identifier) must not open the app")
            XCTAssertFalse(action.options.contains(.destructive), "\(action.identifier) is not destructive")
            XCTAssertFalse(
                action.options.contains(.authenticationRequired),
                "\(action.identifier) works on a locked phone"
            )
        }
    }

    func testThePayloadRoundTripsThroughUserInfo() throws {
        let id = UUID()
        let date = Date(timeIntervalSince1970: 1_766_404_800)
        let notification = CheckNotification(alarmID: id, originalFireDate: date, notifyAt: date.addingTimeInterval(300))

        let payload = try XCTUnwrap(WakeUpCheckPayload(userInfo: notification.userInfo))

        XCTAssertEqual(payload, WakeUpCheckPayload(alarmID: id, originalFireDate: date))
        XCTAssertEqual(
            CheckNotification.id(alarmID: id, originalFireDate: date),
            "wakeupcheck.\(id.uuidString).1766404800"
        )
    }
}

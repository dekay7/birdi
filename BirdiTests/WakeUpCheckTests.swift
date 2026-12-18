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
        // The primary rings at 07:00 and the check alarm 5 minutes and 30 seconds later.
        XCTAssertEqual(rig.primaryRequests.map(\.fireDate), [ring])
        XCTAssertEqual(rig.checkRequests.map(\.fireDate), [ring.addingTimeInterval(330)])

        // The notification is the original time plus the delay, 30 seconds before the alarm.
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
        XCTAssertEqual(rig.checkRequests.map(\.fireDate), [ring.addingTimeInterval(15 * 60 + 30)])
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
            let notifyAt = request.fireDate.addingTimeInterval(-30)
            XCTAssertTrue(rig.notifier.notifications.values.contains { $0.notifyAt == notifyAt })
        }
    }

    // MARK: Plain values

    func testTheNotificationIdentifiersAreWhatTheDelegateExpects() {
        XCTAssertEqual(UserNotificationsCheckNotifier.categoryIdentifier, "WAKE_UP_CHECK")
        XCTAssertEqual(UserNotificationsCheckNotifier.imUpActionIdentifier, "IM_UP")

        let category = UserNotificationsCheckNotifier.category
        XCTAssertEqual(category.identifier, "WAKE_UP_CHECK")
        XCTAssertEqual(category.actions.map(\.identifier), ["IM_UP"])
        XCTAssertEqual(category.actions.first?.title, "I'm up")
        XCTAssertFalse(
            category.actions.first?.options.contains(.foreground) ?? true,
            "tapping I'm up must not open the app"
        )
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

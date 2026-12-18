import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// The time zone notice (SCHED-03) on the fake engine and the fake notifier. The clock stands still at Monday
/// 2026-12-21 09:00 in New York, so a one-time alarm at 09:10 first rings 10 minutes later in New York, and
/// tomorrow in Berlin, where it is already 15:00. A box the test moves stands behind the calendar closure.
@MainActor
final class TimeZoneChangeCoordinatorTests: XCTestCase {
    private struct NotifierFailure: Error {}

    /// The zone the calendar closure reports. Moving it is what a time zone change looks like to the app.
    private final class ZoneBox {
        var identifier: String

        init(_ identifier: String) {
            self.identifier = identifier
        }

        func calendar() -> Calendar {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: identifier)!
            calendar.locale = Locale(identifier: "en_US")
            return calendar
        }
    }

    @MainActor
    private struct Rig {
        let services: AppServices
        let engine: FakeAlarmEngine
        let notifier: FakeTimeZoneNoticeNotifier
        let zone: ZoneBox
        let clock: TestClock
        let defaults: UserDefaults
        let coordinator: TimeZoneChangeCoordinator

        func move(to identifier: String) {
            zone.identifier = identifier
        }

        /// A coordinator on the same defaults, as a relaunch builds one.
        func relaunched() -> TimeZoneChangeCoordinator {
            TimeZoneChangeCoordinator(
                services: services,
                notifier: notifier,
                defaults: defaults,
                locale: Locale(identifier: "en_US")
            )
        }

        func addOneTime(hour: Int, minute: Int, label: String = "", enabled: Bool = true) async -> WakeAlarm {
            var draft = AlarmDraft.newAlarm()
            draft.hour = hour
            draft.minute = minute
            draft.repeatDays = []
            draft.label = label
            draft.isEnabled = enabled
            return await services.library.create(draft)
        }
    }

    private func makeRig(
        notificationsAllowed: Bool = true,
        alarmPermission: EngineAuthorization = .authorized,
        start: String = "America/New_York"
    ) -> Rig {
        let zone = ZoneBox(start)
        let clock = TestClock(zone.calendar().date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 9))!)
        let engine = FakeAlarmEngine(authorization: alarmPermission)
        let notifier = FakeTimeZoneNoticeNotifier(authorized: notificationsAllowed)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: defaults,
            isPad: false,
            now: { clock.now },
            calendar: { zone.calendar() }
        )
        let coordinator = TimeZoneChangeCoordinator(
            services: services,
            notifier: notifier,
            defaults: defaults,
            locale: Locale(identifier: "en_US")
        )
        return Rig(
            services: services,
            engine: engine,
            notifier: notifier,
            zone: zone,
            clock: clock,
            defaults: defaults,
            coordinator: coordinator
        )
    }

    /// Folds the narrow no-break space newer ICU data puts before AM or PM.
    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    // MARK: First launch and a quiet zone

    func testTheFirstCheckStoresTheZoneAndCreatesNoNoticeOrPost() async throws {
        let rig = makeRig()
        _ = await rig.addOneTime(hour: 9, minute: 10)

        let first = rig.coordinator.checkForChange()
        let second = rig.coordinator.checkForChange()

        XCTAssertNil(first)
        XCTAssertNil(second, "the same zone twice does nothing")
        XCTAssertNil(rig.coordinator.notice)
        XCTAssertEqual(rig.defaults.string(forKey: TimeZoneChangeCoordinator.lastSeenZoneKey), "America/New_York")
        XCTAssertTrue(rig.notifier.posts.isEmpty)
    }

    // MARK: Tracer (build 3 case)

    func testTracerAOneTimeAlarmPushedToTomorrowMakesOneNoticeAndOnePost() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        let alarm = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")

        let task = try XCTUnwrap(rig.coordinator.checkForChange())
        await task.value

        let notice = try XCTUnwrap(rig.coordinator.notice)
        XCTAssertEqual(notice.changes.count, 1)
        XCTAssertEqual(notice.changes.first?.alarmID, alarm.id)
        XCTAssertEqual(notice.oldZoneIdentifier, "America/New_York")
        XCTAssertEqual(notice.newZoneIdentifier, "Europe/Berlin")
        XCTAssertEqual(rig.notifier.posts.count, 1)
        let post = try XCTUnwrap(rig.notifier.posts.first)
        XCTAssertEqual(post.id, "birdi.timezone." + notice.id)
        XCTAssertEqual(post.title, "Time zone changed")
        XCTAssertEqual(post.body, notice.notificationBody(locale: Locale(identifier: "en_US")))
        XCTAssertEqual(
            plain(post.body),
            "Your 9:10 AM alarm was set for Mon, Dec 21 at 9:10 AM. It now rings Tue, Dec 22 at 9:10 AM."
        )
        XCTAssertEqual(rig.defaults.string(forKey: TimeZoneChangeCoordinator.lastSeenZoneKey), "Europe/Berlin")
    }

    func testRepeatedChecksAfterAChangeLeaveOneNoticeAndOnePost() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")
        let task = try XCTUnwrap(rig.coordinator.checkForChange())
        await task.value
        let stored = rig.coordinator.notice

        for _ in 0..<3 {
            XCTAssertNil(rig.coordinator.checkForChange())
        }
        await rig.coordinator.lastPostTask?.value

        XCTAssertEqual(rig.coordinator.notice, stored)
        XCTAssertEqual(rig.notifier.posts.count, 1)
        XCTAssertEqual(rig.notifier.postAttempts, 1)
    }

    func testTwoChecksStartedInTheSameTurnGiveOnePost() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")

        let first = rig.coordinator.checkForChange()
        let second = rig.coordinator.checkForChange()
        await first?.value
        await second?.value

        XCTAssertNotNil(first)
        XCTAssertNil(second)
        XCTAssertEqual(rig.notifier.postAttempts, 1)
        XCTAssertEqual(rig.notifier.posts.count, 1)
    }

    func testSeveralMovedAlarmsGiveOneNotificationThatCountsThem() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10, label: "Gym")
        _ = await rig.addOneTime(hour: 9, minute: 20, label: "Work")
        rig.move(to: "Europe/Berlin")

        let task = try XCTUnwrap(rig.coordinator.checkForChange())
        await task.value

        XCTAssertEqual(rig.coordinator.notice?.changes.count, 2)
        XCTAssertEqual(rig.notifier.posts.count, 1)
        XCTAssertEqual(
            rig.notifier.posts.first?.body,
            "Your time zone changed to Berlin. 2 alarms now ring on a different day. Open Birdi for details."
        )
    }

    func testAnAlarmWhoseRingOnlyShiftedWithinTheDayIsNotInTheNotice() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        // 23:00 rings tonight in New York and tonight in Los Angeles: a normal trip, nothing to tell.
        _ = await rig.addOneTime(hour: 23, minute: 0)
        rig.move(to: "America/Los_Angeles")

        let task = rig.coordinator.checkForChange()

        XCTAssertNil(task)
        XCTAssertNil(rig.coordinator.notice)
        XCTAssertTrue(rig.notifier.posts.isEmpty)
    }

    // MARK: Permission and failure

    func testWithoutNotificationPermissionTheNoticeExistsAndNothingIsPosted() async throws {
        let rig = makeRig(notificationsAllowed: false)
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")

        let task = try XCTUnwrap(rig.coordinator.checkForChange())
        await task.value

        XCTAssertNotNil(rig.coordinator.notice)
        XCTAssertNotNil(rig.coordinator.visibleNotice())
        XCTAssertEqual(rig.notifier.postAttempts, 0, "no post and no permission prompt")
        XCTAssertTrue(rig.notifier.posts.isEmpty)
    }

    func testAFailingPostLeavesTheNoticeRecordsTheErrorAndIsNotRetried() async throws {
        let rig = makeRig()
        rig.notifier.failure = NotifierFailure()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")

        let task = try XCTUnwrap(rig.coordinator.checkForChange())
        await task.value

        XCTAssertNotNil(rig.coordinator.notice)
        XCTAssertNotNil(rig.coordinator.lastNotificationError)
        XCTAssertEqual(rig.notifier.postAttempts, 1)

        XCTAssertNil(rig.coordinator.checkForChange())
        XCTAssertEqual(rig.notifier.postAttempts, 1, "a failed post is not retried")
    }

    // MARK: Nothing to tell

    func testNoEnabledAlarmsStoreTheZoneAndGiveNoNotice() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10, enabled: false)
        rig.move(to: "Europe/Berlin")

        XCTAssertNil(rig.coordinator.checkForChange())

        XCTAssertNil(rig.coordinator.notice)
        XCTAssertEqual(rig.defaults.string(forKey: TimeZoneChangeCoordinator.lastSeenZoneKey), "Europe/Berlin")
        XCTAssertTrue(rig.notifier.posts.isEmpty)
    }

    func testRingAlarmsOffClearsAnOlderNoticeAndPostsNothing() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")
        await rig.coordinator.checkForChange()?.value
        XCTAssertNotNil(rig.coordinator.notice)

        rig.services.settings.ringAlarmsOnThisDevice = false
        rig.move(to: "Asia/Tokyo")

        XCTAssertNil(rig.coordinator.checkForChange())
        XCTAssertNil(rig.coordinator.notice)
        XCTAssertEqual(rig.notifier.posts.count, 1, "only the first change posted")
    }

    func testDeniedAlarmPermissionGivesNoNotice() async throws {
        let rig = makeRig(alarmPermission: .denied)
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")

        XCTAssertNil(rig.coordinator.checkForChange())

        XCTAssertNil(rig.coordinator.notice)
        XCTAssertTrue(rig.notifier.posts.isEmpty)
    }

    // MARK: A second change

    func testASecondChangeReplacesTheFirstNoticeAndPostsOnceMore() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        let alarm = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")
        await rig.coordinator.checkForChange()?.value
        let first = try XCTUnwrap(rig.coordinator.notice)

        // Back in New York the ring that moved to tomorrow in Berlin is today again.
        rig.move(to: "America/New_York")
        await rig.coordinator.checkForChange()?.value

        let second = try XCTUnwrap(rig.coordinator.notice)
        XCTAssertNotEqual(second.id, first.id)
        XCTAssertEqual(second.newZoneIdentifier, "America/New_York")
        XCTAssertEqual(second.changes.map(\.alarmID), [alarm.id])
        XCTAssertEqual(rig.notifier.posts.count, 2)
        XCTAssertEqual(rig.notifier.posts.map(\.id), [
            "birdi.timezone." + first.id, "birdi.timezone." + second.id,
        ])
    }

    func testAChangeThatMovesNothingClearsTheOlderNotice() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")
        await rig.coordinator.checkForChange()?.value
        XCTAssertNotNil(rig.coordinator.notice)

        // Paris and Berlin share an offset, so the ring does not move.
        rig.move(to: "Europe/Paris")
        XCTAssertNil(rig.coordinator.checkForChange())

        XCTAssertNil(rig.coordinator.notice)
        XCTAssertNil(rig.defaults.data(forKey: TimeZoneChangeCoordinator.noticeKey))
        XCTAssertEqual(rig.notifier.posts.count, 1)
    }

    // MARK: Persistence, dismissal and expiry

    func testTheNoticeAndTheStoredZoneSurviveARelaunch() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")
        await rig.coordinator.checkForChange()?.value
        let stored = try XCTUnwrap(rig.coordinator.notice)

        let relaunched = rig.relaunched()

        XCTAssertEqual(relaunched.notice, stored)
        XCTAssertNil(relaunched.checkForChange(), "the zone was stored before the first coordinator went away")
        XCTAssertEqual(relaunched.notice, stored)
        XCTAssertEqual(rig.notifier.posts.count, 1)
    }

    func testDismissClearsTheNoticeForGood() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")
        await rig.coordinator.checkForChange()?.value
        let scheduledBefore = rig.engine.scheduleCallCount

        rig.coordinator.dismiss()

        XCTAssertNil(rig.coordinator.notice)
        XCTAssertNil(rig.coordinator.visibleNotice())
        XCTAssertNil(rig.relaunched().notice)
        XCTAssertNil(rig.coordinator.checkForChange())
        XCTAssertNil(rig.coordinator.notice)
        XCTAssertEqual(rig.engine.scheduleCallCount, scheduledBefore, "dismissing schedules nothing")
    }

    func testTheNoticeIsHiddenOnceTheClockPassesTheLastNewRingAndTheNextCheckClearsIt() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.move(to: "Europe/Berlin")
        await rig.coordinator.checkForChange()?.value
        let newRing = try XCTUnwrap(rig.coordinator.notice?.changes.first?.newRing)

        rig.clock.now = newRing.addingTimeInterval(-1)
        XCTAssertNotNil(rig.coordinator.visibleNotice())

        rig.clock.now = newRing
        XCTAssertNil(rig.coordinator.visibleNotice())
        XCTAssertNotNil(rig.coordinator.notice, "still stored until a check runs")

        XCTAssertNil(rig.coordinator.checkForChange())
        XCTAssertNil(rig.coordinator.notice)
        XCTAssertNil(rig.defaults.data(forKey: TimeZoneChangeCoordinator.noticeKey))
    }

    // MARK: Bad stored values (T-01-36)

    func testAnUnknownStoredZoneAndAnUndecodableStoredNoticeAreTreatedAsAbsent() async throws {
        let rig = makeRig()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        rig.defaults.set("Not/AZone", forKey: TimeZoneChangeCoordinator.lastSeenZoneKey)
        rig.defaults.set(Data("not json".utf8), forKey: TimeZoneChangeCoordinator.noticeKey)

        let relaunched = rig.relaunched()
        XCTAssertNil(relaunched.notice, "an undecodable stored notice counts as none")

        XCTAssertNil(relaunched.checkForChange())
        XCTAssertNil(relaunched.notice)
        XCTAssertEqual(
            rig.defaults.string(forKey: TimeZoneChangeCoordinator.lastSeenZoneKey),
            "America/New_York",
            "the current zone is stored again"
        )
        XCTAssertTrue(rig.notifier.posts.isEmpty)
    }

    // MARK: No scheduling change

    func testTheCheckChangesNoScheduledAlarm() async throws {
        let rig = makeRig()
        rig.coordinator.checkForChange()
        _ = await rig.addOneTime(hour: 9, minute: 10)
        let before = rig.engine.scheduled.mapValues(\.fireDate)
        let callsBefore = (rig.engine.scheduleCallCount, rig.engine.cancelledIDs.count)
        rig.move(to: "Europe/Berlin")

        await rig.coordinator.checkForChange()?.value

        XCTAssertEqual(rig.engine.scheduled.mapValues(\.fireDate), before)
        XCTAssertEqual(rig.engine.scheduleCallCount, callsBefore.0)
        XCTAssertEqual(rig.engine.cancelledIDs.count, callsBefore.1)
    }
}

import BackgroundTasks
import BirdiCore
import BirdiShared
import SwiftUI
import XCTest

@testable import Birdi

/// The resync triggers, with a private NotificationCenter, the fake engine and a recording stand-in for the
/// system's refresh scheduler. Whether iOS ever runs a background refresh is checked on a device.
@MainActor
final class AppLifecycleTests: XCTestCase {
    private final class Submissions {
        var requests: [BGAppRefreshTaskRequest] = []
        var failure: Error?
    }

    private struct SubmitFailure: Error {}

    private struct Rig {
        let services: AppServices
        let center: NotificationCenter
        let lifecycle: AppLifecycle
        let submissions: Submissions
        let now: Date
    }

    private func makeRig(failSubmit: Bool = false) -> Rig {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let services = AppServices.make(
            engine: FakeAlarmEngine(authorization: .authorized),
            inMemory: true,
            defaults: UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!,
            isPad: false,
            now: { now },
            calendar: { calendar }
        )
        let center = NotificationCenter()
        let submissions = Submissions()
        if failSubmit { submissions.failure = SubmitFailure() }
        let lifecycle = AppLifecycle(
            services: services,
            notificationCenter: center,
            now: { now },
            submitRefresh: { request in
                if let failure = submissions.failure { throw failure }
                submissions.requests.append(request)
            }
        )
        return Rig(services: services, center: center, lifecycle: lifecycle, submissions: submissions, now: now)
    }

    /// Notifications reach the observer through the main queue, so wait for the trigger to register.
    private func waitForReason(_ reason: ResyncReason, in rig: Rig) async throws {
        var waited = 0
        while rig.lifecycle.lastResyncReason != reason, waited < 200 {
            try await Task.sleep(for: .milliseconds(25))
            waited += 1
        }
        XCTAssertEqual(rig.lifecycle.lastResyncReason, reason)
        await rig.lifecycle.lastResyncTask?.value
    }

    func testATimeZoneChangeTriggersAResyncWithTheTimeZoneReason() async throws {
        let rig = makeRig()
        rig.lifecycle.start()
        let before = rig.services.scheduler.passCount

        rig.center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        try await waitForReason(.timeZoneChange, in: rig)

        XCTAssertEqual(rig.services.scheduler.passCount, before + 1)
    }

    func testADayChangeTriggersAResyncWithTheDayChangeReason() async throws {
        let rig = makeRig()
        rig.lifecycle.start()
        let before = rig.services.scheduler.passCount

        rig.center.post(name: .NSCalendarDayChanged, object: nil)
        try await waitForReason(.dayChange, in: rig)

        XCTAssertEqual(rig.services.scheduler.passCount, before + 1)
    }

    func testStartingTwiceStillResyncsOncePerNotification() async throws {
        let rig = makeRig()
        rig.lifecycle.start()
        rig.lifecycle.start()
        let before = rig.services.scheduler.passCount

        rig.center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        try await waitForReason(.timeZoneChange, in: rig)

        XCTAssertEqual(rig.services.scheduler.passCount, before + 1)
    }

    func testNothingResyncsBeforeStartOrAfterStop() async throws {
        let rig = makeRig()
        rig.center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertNil(rig.lifecycle.lastResyncReason)

        rig.lifecycle.start()
        rig.lifecycle.stop()
        rig.center.post(name: .NSCalendarDayChanged, object: nil)
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertNil(rig.lifecycle.lastResyncReason)
    }

    func testReturningToTheForegroundResyncs() async throws {
        let rig = makeRig()
        let before = rig.services.scheduler.passCount

        rig.lifecycle.handleScenePhase(.active)
        XCTAssertEqual(rig.lifecycle.lastResyncReason, .foreground)
        await rig.lifecycle.lastResyncTask?.value

        XCTAssertEqual(rig.services.scheduler.passCount, before + 1)
        XCTAssertTrue(rig.submissions.requests.isEmpty, "foregrounding does not ask for a refresh")
    }

    func testInactiveChangesNothing() async {
        let rig = makeRig()
        rig.lifecycle.handleScenePhase(.inactive)
        XCTAssertNil(rig.lifecycle.lastResyncReason)
        XCTAssertTrue(rig.submissions.requests.isEmpty)
    }

    func testGoingToTheBackgroundSubmitsTheNextRefreshAboutTwelveHoursOut() throws {
        let rig = makeRig()

        rig.lifecycle.handleScenePhase(.background)

        let request = try XCTUnwrap(rig.submissions.requests.first)
        XCTAssertEqual(rig.submissions.requests.count, 1)
        XCTAssertEqual(request.identifier, AppLifecycle.refreshTaskIdentifier)
        XCTAssertEqual(request.earliestBeginDate, rig.now.addingTimeInterval(12 * 60 * 60))
        XCTAssertNil(rig.lifecycle.lastResyncReason, "the background phase submits a request and does not resync")
    }

    func testARefusedRefreshRequestIsIgnored() {
        let rig = makeRig(failSubmit: true)
        rig.lifecycle.handleScenePhase(.background)
        XCTAssertTrue(rig.submissions.requests.isEmpty)
    }

    func testTheBackgroundRefreshResyncsAndAsksForTheNextRun() async throws {
        let rig = makeRig()
        await rig.services.library.create(AlarmDraft.newAlarm())
        let before = rig.services.scheduler.passCount

        await rig.lifecycle.runBackgroundRefresh()

        XCTAssertEqual(rig.lifecycle.lastResyncReason, .backgroundRefresh)
        XCTAssertEqual(rig.services.scheduler.passCount, before + 1)
        XCTAssertEqual(rig.submissions.requests.count, 1)
        XCTAssertEqual(rig.submissions.requests.first?.earliestBeginDate, rig.now.addingTimeInterval(12 * 60 * 60))
    }

    // MARK: Time zone notice (SCHED-03)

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
    private struct ZoneRig {
        let services: AppServices
        let center: NotificationCenter
        let lifecycle: AppLifecycle
        let notifier: FakeTimeZoneNoticeNotifier
        let zone: ZoneBox
        let defaults: UserDefaults
        let now: Date

        /// A one-time 09:10 alarm: ten minutes away in New York at 09:00, tomorrow in Berlin at 15:00.
        func addAlarm() async {
            var draft = AlarmDraft.newAlarm()
            draft.hour = 9
            draft.minute = 10
            draft.repeatDays = []
            await services.library.create(draft)
        }
    }

    private func makeZoneRig(notificationsAllowed: Bool = true) -> ZoneRig {
        let zone = ZoneBox("America/New_York")
        let now = zone.calendar().date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 9))!
        let notifier = FakeTimeZoneNoticeNotifier(authorized: notificationsAllowed)
        let defaults = UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
        let services = AppServices.make(
            engine: FakeAlarmEngine(authorization: .authorized),
            inMemory: true,
            defaults: defaults,
            isPad: false,
            timeZoneNotifier: notifier,
            now: { now },
            calendar: { zone.calendar() }
        )
        let center = NotificationCenter()
        let lifecycle = AppLifecycle(
            services: services,
            notificationCenter: center,
            now: { now },
            submitRefresh: { _ in }
        )
        return ZoneRig(
            services: services, center: center, lifecycle: lifecycle, notifier: notifier,
            zone: zone, defaults: defaults, now: now
        )
    }

    private func waitForReason(_ reason: ResyncReason, in rig: ZoneRig) async throws {
        var waited = 0
        while rig.lifecycle.lastResyncReason != reason, waited < 200 {
            try await Task.sleep(for: .milliseconds(25))
            waited += 1
        }
        XCTAssertEqual(rig.lifecycle.lastResyncReason, reason)
        await rig.lifecycle.lastResyncTask?.value
    }

    func testStartStoresTheZoneOnAFirstLaunchAndShowsNothing() async throws {
        let rig = makeZoneRig()
        await rig.addAlarm()

        rig.lifecycle.start()

        XCTAssertNotNil(rig.services.timeZoneChanges)
        XCTAssertNil(rig.services.timeZoneChanges.notice)
        XCTAssertEqual(
            rig.defaults.string(forKey: TimeZoneChangeCoordinator.lastSeenZoneKey),
            "America/New_York",
            "the coordinator is built on the same defaults as the scheduler"
        )
        XCTAssertTrue(rig.notifier.posts.isEmpty)
    }

    func testATimeZoneEventShowsOneNoticeAndPostsOnceAndAForegroundAddsNone() async throws {
        let rig = makeZoneRig()
        await rig.addAlarm()
        rig.lifecycle.start()
        rig.zone.identifier = "Europe/Berlin"

        rig.center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        try await waitForReason(.timeZoneChange, in: rig)
        await rig.services.timeZoneChanges.lastPostTask?.value

        XCTAssertEqual(rig.services.timeZoneChanges.notice?.changes.count, 1)
        XCTAssertEqual(rig.notifier.posts.count, 1)

        rig.lifecycle.handleScenePhase(.active)
        await rig.lifecycle.lastResyncTask?.value
        await rig.services.timeZoneChanges.lastPostTask?.value

        XCTAssertEqual(rig.notifier.postAttempts, 1, "the foreground right after the event posts nothing more")
        XCTAssertEqual(rig.services.timeZoneChanges.notice?.changes.count, 1)
    }

    func testAChangeTheEventNeverReportedIsFoundByTheForeground() async throws {
        let rig = makeZoneRig()
        await rig.addAlarm()
        rig.lifecycle.start()
        rig.zone.identifier = "Europe/Berlin"

        rig.lifecycle.handleScenePhase(.active)
        await rig.lifecycle.lastResyncTask?.value
        await rig.services.timeZoneChanges.lastPostTask?.value

        XCTAssertEqual(rig.services.timeZoneChanges.notice?.changes.count, 1)
        XCTAssertEqual(rig.notifier.posts.count, 1)
    }

    func testAChangeTheEventNeverReportedIsFoundByTheBackgroundRefresh() async throws {
        let rig = makeZoneRig()
        await rig.addAlarm()
        rig.lifecycle.start()
        rig.zone.identifier = "Europe/Berlin"

        await rig.lifecycle.runBackgroundRefresh()
        await rig.services.timeZoneChanges.lastPostTask?.value

        XCTAssertEqual(rig.services.timeZoneChanges.notice?.changes.count, 1)
        XCTAssertEqual(rig.notifier.posts.count, 1)
    }

    func testALaunchAfterAChangeShowsTheNoticeAndPostsOnce() async throws {
        let rig = makeZoneRig()
        await rig.addAlarm()
        // The previous run stored the zone, then Birdi was closed while the zone moved.
        rig.services.timeZoneChanges.checkForChange()
        rig.zone.identifier = "Europe/Berlin"
        let relaunched = AppLifecycle(
            services: rig.services,
            notificationCenter: NotificationCenter(),
            now: { rig.now },
            submitRefresh: { _ in }
        )

        relaunched.start()
        await rig.services.timeZoneChanges.lastPostTask?.value

        XCTAssertEqual(rig.services.timeZoneChanges.notice?.changes.count, 1)
        XCTAssertEqual(rig.notifier.posts.count, 1)
    }

    func testASlowPostDoesNotStopTheResync() async throws {
        let rig = makeZoneRig()
        await rig.addAlarm()
        rig.lifecycle.start()
        rig.notifier.holdPosts = true
        rig.zone.identifier = "Europe/Berlin"
        let before = rig.services.scheduler.passCount

        rig.lifecycle.handleScenePhase(.active)
        await rig.lifecycle.lastResyncTask?.value

        XCTAssertEqual(rig.services.scheduler.passCount, before + 1, "the pass ran while the post was waiting")
        var waited = 0
        while rig.notifier.postAttempts == 0, waited < 200 {
            try await Task.sleep(for: .milliseconds(10))
            waited += 1
        }
        XCTAssertEqual(rig.notifier.postAttempts, 1)
        XCTAssertTrue(rig.notifier.posts.isEmpty, "the post is still waiting")

        rig.notifier.releasePosts()
        await rig.services.timeZoneChanges.lastPostTask?.value

        XCTAssertEqual(rig.notifier.posts.count, 1)
    }

    func testWithNotificationsNotAllowedTheNoticeShowsAndNothingIsPosted() async throws {
        let rig = makeZoneRig(notificationsAllowed: false)
        await rig.addAlarm()
        rig.lifecycle.start()
        rig.zone.identifier = "Europe/Berlin"

        rig.lifecycle.handleScenePhase(.active)
        await rig.lifecycle.lastResyncTask?.value
        await rig.services.timeZoneChanges.lastPostTask?.value

        XCTAssertNotNil(rig.services.timeZoneChanges.visibleNotice())
        XCTAssertEqual(rig.notifier.postAttempts, 0)
    }

    func testTheRefreshIdentifierIsTheBundleIdentifierPlusRefreshAndIsPermitted() throws {
        let bundleID = try XCTUnwrap(Bundle.main.bundleIdentifier)
        XCTAssertEqual(AppLifecycle.refreshTaskIdentifier, bundleID + ".refresh")

        let permitted = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String]
        XCTAssertEqual(permitted?.contains(AppLifecycle.refreshTaskIdentifier), true)
    }
}

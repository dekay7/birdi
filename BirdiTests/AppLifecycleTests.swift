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

    func testTheRefreshIdentifierIsTheBundleIdentifierPlusRefreshAndIsPermitted() throws {
        let bundleID = try XCTUnwrap(Bundle.main.bundleIdentifier)
        XCTAssertEqual(AppLifecycle.refreshTaskIdentifier, bundleID + ".refresh")

        let permitted = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String]
        XCTAssertEqual(permitted?.contains(AppLifecycle.refreshTaskIdentifier), true)
    }
}

import BackgroundTasks
import BirdiCore
import UIKit
import XCTest

@testable import Birdi

/// The refresh log (SCHED-03, SCHED-04) and the Background refresh block built from it. Whether iOS ever runs a
/// background refresh, and what the real Background App Refresh setting says, are checked on a device.
@MainActor
final class RefreshLogTests: XCTestCase {
    private let allReasons: [ResyncReason] = [
        .launch, .foreground, .edit, .timeZoneChange, .dayChange, .backgroundRefresh,
        .authorizationChange, .settingsChange, .alarmEvent,
    ]

    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
    }

    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    private func newYork() -> Calendar {
        var calendar = SchedulerHarness.newCalendar()
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    // MARK: The log

    func testNothingRecordedReadsAsNone() {
        let log = RefreshLog(defaults: makeDefaults())

        for reason in allReasons {
            XCTAssertNil(log.lastRun(of: reason), "\(reason)")
        }
        XCTAssertNil(log.latest()?.reason)
    }

    func testARecordedTimeIsReadBackAlsoThroughASecondLogOnTheSameDefaults() {
        let defaults = makeDefaults()
        let time = Date(timeIntervalSince1970: 1_766_404_800)

        RefreshLog(defaults: defaults).record(.backgroundRefresh, at: time)

        XCTAssertEqual(RefreshLog(defaults: defaults).lastRun(of: .backgroundRefresh), time)
        XCTAssertNil(RefreshLog(defaults: defaults).lastRun(of: .timeZoneChange))
    }

    func testLatestIsTheNewestAcrossReasons() {
        let log = RefreshLog(defaults: makeDefaults())
        log.record(.foreground, at: Date(timeIntervalSince1970: 1_766_404_800))
        log.record(.dayChange, at: Date(timeIntervalSince1970: 1_766_404_900))
        log.record(.timeZoneChange, at: Date(timeIntervalSince1970: 1_766_404_850))

        XCTAssertEqual(log.latest()?.reason, .dayChange)
        XCTAssertEqual(log.latest()?.at, Date(timeIntervalSince1970: 1_766_404_900))
    }

    func testAStoredValueThatIsNotADictionaryOfNumbersReadsAsNone() {
        let defaults = makeDefaults()
        defaults.set("not a dictionary", forKey: RefreshLog.defaultsKey)
        XCTAssertNil(RefreshLog(defaults: defaults).latest()?.reason)

        defaults.set(["backgroundRefresh": "yesterday"], forKey: RefreshLog.defaultsKey)
        XCTAssertNil(RefreshLog(defaults: defaults).lastRun(of: .backgroundRefresh))
    }

    func testAReasonNameBirdiDoesNotKnowReadsAsNone() {
        let defaults = makeDefaults()
        defaults.set(["somethingNew": 1_766_404_800.0], forKey: RefreshLog.defaultsKey)

        XCTAssertNil(RefreshLog(defaults: defaults).latest()?.reason)
    }

    func testAZeroOrNegativeTimeReadsAsNone() {
        let defaults = makeDefaults()
        defaults.set(["backgroundRefresh": 0.0, "foreground": -5.0], forKey: RefreshLog.defaultsKey)
        let log = RefreshLog(defaults: defaults)

        XCTAssertNil(log.lastRun(of: .backgroundRefresh))
        XCTAssertNil(log.lastRun(of: .foreground))
        XCTAssertNil(log.latest()?.reason)
    }

    // MARK: The last request Birdi sent to iOS

    func testNoRequestRecordedReadsAsNone() {
        XCTAssertNil(RefreshLog(defaults: makeDefaults()).lastRequest())
    }

    func testAnAcceptedRequestIsReadBackAlsoThroughASecondLog() {
        let defaults = makeDefaults()
        let asked = Date(timeIntervalSince1970: 1_766_404_800)
        let earliest = Date(timeIntervalSince1970: 1_766_448_000)

        RefreshLog(defaults: defaults).recordRequest(asked: asked, earliestStart: earliest, outcome: .accepted)

        XCTAssertEqual(
            RefreshLog(defaults: defaults).lastRequest(),
            RefreshRequestStamp(askedAt: asked, earliestStart: earliest, outcome: .accepted)
        )
    }

    func testARefusedRequestKeepsItsCleanedAndBoundedErrorText() {
        let defaults = makeDefaults()
        let log = RefreshLog(defaults: defaults)
        let asked = Date(timeIntervalSince1970: 1_766_404_800)
        let long = "bad \u{2014} thing\n" + String(repeating: "x", count: 400)

        log.recordRequest(asked: asked, earliestStart: nil, outcome: .refused(long))

        guard case .refused(let text)? = log.lastRequest()?.outcome else { return XCTFail("expected a refusal") }
        XCTAssertLessThanOrEqual(text.count, RefreshRequestStamp.maxErrorLength)
        XCTAssertFalse(text.contains("\u{2014}"))
        XCTAssertFalse(text.contains("\n"))
        XCTAssertTrue(text.hasPrefix("bad - thing x"))
        XCTAssertNil(log.lastRequest()?.earliestStart)
    }

    func testTheNewestRequestReplacesTheOlderOne() {
        let log = RefreshLog(defaults: makeDefaults())
        log.recordRequest(asked: Date(timeIntervalSince1970: 1_766_404_800), earliestStart: nil, outcome: .refused("no"))
        log.recordRequest(asked: Date(timeIntervalSince1970: 1_766_404_900), earliestStart: nil, outcome: .accepted)

        XCTAssertEqual(log.lastRequest()?.outcome, .accepted)
        XCTAssertEqual(log.lastRequest()?.askedAt, Date(timeIntervalSince1970: 1_766_404_900))
    }

    func testAStoredRequestOfTheWrongShapeReadsAsNone() {
        let defaults = makeDefaults()
        let log = RefreshLog(defaults: defaults)
        let bad: [Any] = [
            "not a dictionary",
            ["at": "yesterday", "accepted": true],
            ["at": 1_766_404_800.0, "accepted": "yes"],
            ["at": 1_766_404_800.0],
            ["at": 0.0, "accepted": true],
            ["at": -5.0, "accepted": true],
            ["accepted": true],
        ]
        for value in bad {
            defaults.set(value, forKey: RefreshLog.requestKey)
            XCTAssertNil(log.lastRequest(), "\(value)")
        }
    }

    func testANonFiniteTimeIsNeverStoredOrRead() {
        let defaults = makeDefaults()
        let log = RefreshLog(defaults: defaults)

        log.recordRequest(asked: Date(timeIntervalSince1970: .infinity), earliestStart: nil, outcome: .accepted)
        XCTAssertNil(log.lastRequest(), "a non-finite asked time records nothing")

        let asked = Date(timeIntervalSince1970: 1_766_404_800)
        log.recordRequest(asked: asked, earliestStart: Date(timeIntervalSince1970: .nan), outcome: .accepted)
        XCTAssertEqual(log.lastRequest()?.askedAt, asked)
        XCTAssertNil(log.lastRequest()?.earliestStart, "a non-finite earliest time counts as none")
    }

    func testARefusalWithoutTextOrWithAnOverlongStoredTextStillReadsPlainly() {
        let defaults = makeDefaults()
        let log = RefreshLog(defaults: defaults)

        defaults.set(["at": 1_766_404_800.0, "accepted": false], forKey: RefreshLog.requestKey)
        XCTAssertEqual(log.lastRequest()?.outcome, .refused("unknown error"))

        defaults.set(
            ["at": 1_766_404_800.0, "accepted": false, "error": String(repeating: "y", count: 1000)],
            forKey: RefreshLog.requestKey
        )
        guard case .refused(let text)? = log.lastRequest()?.outcome else { return XCTFail("expected a refusal") }
        XCTAssertEqual(text.count, RefreshRequestStamp.maxErrorLength)
    }

    func testTheSchedulersOwnErrorsGetPlainSentencesWithoutAnEmDash() {
        let cases: [(BGTaskScheduler.Error.Code, String)] = [
            (.unavailable, "iOS says background refresh is not available for Birdi."),
            (.tooManyPendingTaskRequests, "iOS says too many refresh requests are already waiting."),
            (.notPermitted, "iOS did not permit this request. Birdi's refresh name may not be allowed."),
        ]
        for (code, words) in cases {
            XCTAssertEqual(RefreshRequestOutcome.refused(by: BGTaskScheduler.Error(code)), .refused(words))
            XCTAssertFalse(words.contains("\u{2014}"))
        }
    }

    func testAnyOtherErrorUsesItsCleanedDescription() {
        let error = NSError(
            domain: "test", code: 9, userInfo: [NSLocalizedDescriptionKey: "line one\nline \u{2014} two"])

        XCTAssertEqual(RefreshRequestOutcome.refused(by: error), .refused("line one line - two"))
    }

    // MARK: The lifecycle records what it asked iOS for

    func testScheduleNextRefreshRecordsTheTimeTheEarliestStartAndAcceptance() {
        let rig = makeRig()

        rig.lifecycle.scheduleNextRefresh()

        XCTAssertEqual(rig.submissions.requests.count, 1)
        XCTAssertEqual(
            rig.services.refreshLog.lastRequest(),
            RefreshRequestStamp(
                askedAt: rig.now,
                earliestStart: rig.now.addingTimeInterval(AppLifecycle.refreshInterval),
                outcome: .accepted
            )
        )
    }

    func testScheduleNextRefreshRecordsTheErrorWhenTheSystemRefuses() {
        let rig = makeRig(failSubmit: true)

        rig.lifecycle.scheduleNextRefresh()

        XCTAssertTrue(rig.submissions.requests.isEmpty)
        let stamp = rig.services.refreshLog.lastRequest()
        XCTAssertEqual(stamp?.askedAt, rig.now)
        XCTAssertEqual(stamp?.earliestStart, rig.now.addingTimeInterval(AppLifecycle.refreshInterval))
        guard case .refused(let text)? = stamp?.outcome else { return XCTFail("expected a refusal") }
        XCTAssertFalse(text.isEmpty)
        XCTAssertFalse(text.contains("\u{2014}"))
    }

    func testTheSchedulersOwnRefusalIsRecordedInPlainWords() {
        let rig = makeRig()
        rig.submissions.failure = BGTaskScheduler.Error(.notPermitted)

        rig.lifecycle.scheduleNextRefresh()

        XCTAssertEqual(
            rig.services.refreshLog.lastRequest()?.outcome,
            .refused("iOS did not permit this request. Birdi's refresh name may not be allowed.")
        )
    }

    func testTheBackgroundRefreshAlsoRecordsItsNextRequest() async {
        let rig = makeRig()

        await rig.lifecycle.runBackgroundRefresh()

        XCTAssertEqual(rig.services.refreshLog.lastRequest()?.outcome, .accepted)
        XCTAssertEqual(rig.services.refreshLog.lastRequest()?.askedAt, rig.now)
    }

    // MARK: The lifecycle records its triggers

    private final class Submissions {
        var requests: [BGAppRefreshTaskRequest] = []
        var failure: Error?
        /// What the log held for the background refresh at the moment the next request was submitted.
        var loggedAtSubmit: Date?
    }

    private struct SubmitFailure: Error {}

    private struct Rig {
        let services: AppServices
        let lifecycle: AppLifecycle
        let submissions: Submissions
        let now: Date
    }

    private func makeRig(failSubmit: Bool = false) -> Rig {
        let calendar = newYork()
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let services = AppServices.make(
            engine: FakeAlarmEngine(authorization: .authorized),
            inMemory: true,
            defaults: makeDefaults(),
            isPad: false,
            now: { now },
            calendar: { calendar }
        )
        let submissions = Submissions()
        if failSubmit { submissions.failure = SubmitFailure() }
        let lifecycle = AppLifecycle(
            services: services,
            notificationCenter: NotificationCenter(),
            now: { now },
            submitRefresh: { [unowned services] request in
                submissions.loggedAtSubmit = services.refreshLog.lastRun(of: .backgroundRefresh)
                if let failure = submissions.failure { throw failure }
                submissions.requests.append(request)
            }
        )
        return Rig(services: services, lifecycle: lifecycle, submissions: submissions, now: now)
    }

    func testTheBackgroundRefreshIsRecordedAtTheInjectedTimeBeforeTheNextRequest() async {
        let rig = makeRig()
        let passesBefore = rig.services.scheduler.passCount

        await rig.lifecycle.runBackgroundRefresh()

        XCTAssertEqual(rig.services.refreshLog.lastRun(of: .backgroundRefresh), rig.now)
        XCTAssertEqual(rig.submissions.loggedAtSubmit, rig.now, "recorded before the next request was submitted")
        XCTAssertEqual(rig.submissions.requests.count, 1)
        XCTAssertEqual(rig.lifecycle.lastResyncReason, .backgroundRefresh)
        XCTAssertGreaterThan(rig.services.scheduler.passCount, passesBefore, "the refresh still resyncs")
    }

    func testTheBackgroundRefreshIsRecordedAlsoWhenTheSystemRefusesTheNextRequest() async {
        let rig = makeRig(failSubmit: true)
        let passesBefore = rig.services.scheduler.passCount

        await rig.lifecycle.runBackgroundRefresh()

        XCTAssertEqual(rig.services.refreshLog.lastRun(of: .backgroundRefresh), rig.now)
        XCTAssertTrue(rig.submissions.requests.isEmpty)
        XCTAssertGreaterThan(rig.services.scheduler.passCount, passesBefore)
    }

    func testForegroundTimeZoneAndDayResyncsRecordTheirOwnReasonAndTime() async {
        let rig = makeRig()

        for reason in [ResyncReason.foreground, .timeZoneChange, .dayChange] {
            XCTAssertNil(rig.services.refreshLog.lastRun(of: reason))
            await rig.lifecycle.resync(reason).value
            XCTAssertEqual(rig.services.refreshLog.lastRun(of: reason), rig.now, "\(reason)")
        }
        XCTAssertNil(rig.services.refreshLog.lastRun(of: .backgroundRefresh), "only its own reason is recorded")
    }

    // MARK: Plain words and the system's answer

    func testEveryReasonHasDistinctPlainWordsWithoutAnEmDash() {
        let expected: [ResyncReason: String] = [
            .launch: "Birdi opening",
            .foreground: "Birdi coming to the front",
            .edit: "an alarm change",
            .timeZoneChange: "a time zone change",
            .dayChange: "a new day",
            .backgroundRefresh: "a background refresh",
            .authorizationChange: "an alarm permission change",
            .settingsChange: "a settings change",
            .alarmEvent: "an alarm event",
        ]
        XCTAssertEqual(Set(expected.keys), Set(allReasons))
        for reason in allReasons {
            XCTAssertEqual(reason.plainWords, expected[reason], "\(reason)")
            XCTAssertFalse(reason.plainWords.contains("\u{2014}"))
        }
        XCTAssertEqual(Set(allReasons.map(\.plainWords)).count, allReasons.count)
    }

    func testTheSystemsBackgroundRefreshStatusMapsToTheThreeCases() {
        XCTAssertEqual(BackgroundRefreshAvailability(UIBackgroundRefreshStatus.available), .available)
        XCTAssertEqual(BackgroundRefreshAvailability(UIBackgroundRefreshStatus.denied), .denied)
        XCTAssertEqual(BackgroundRefreshAvailability(UIBackgroundRefreshStatus.restricted), .restricted)
    }

    // MARK: The report the lab builds

    private final class StatusReader {
        var answer: BackgroundRefreshAvailability = .available
        var reads = 0
    }

    private func makeLab(log: RefreshLog, reader: StatusReader, defaults: UserDefaults) -> DiagnosticsPreviewLab {
        let calendar = newYork()
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        return DiagnosticsPreviewLab(
            notifier: FakePreviewNotifier(),
            defaults: defaults,
            now: { now },
            calendar: { calendar },
            locale: Locale(identifier: "en_US"),
            refreshLog: log,
            backgroundRefreshStatus: {
                reader.reads += 1
                return reader.answer
            }
        )
    }

    func testTheReportSaysNeverFiveTimesWhenNothingWasRecorded() {
        let defaults = makeDefaults()
        let reader = StatusReader()
        let lab = makeLab(log: RefreshLog(defaults: defaults), reader: reader, defaults: defaults)

        let report = lab.backgroundRefreshReport()

        XCTAssertEqual(report.rows[0].value, "On for Birdi.")
        XCTAssertEqual(report.rows[1...5].map(\.value), ["never", "never", "never", "never", "never"])
    }

    func testTheReportShowsTheRecordedTimesAndTheTriggerWords() {
        let defaults = makeDefaults()
        let log = RefreshLog(defaults: defaults)
        let calendar = newYork()
        let refresh = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 3, minute: 12))!
        let zone = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 9, minute: 30))!
        let foreground = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 8, minute: 5))!
        log.record(.backgroundRefresh, at: refresh)
        log.record(.timeZoneChange, at: zone)
        log.record(.foreground, at: foreground)
        let lab = makeLab(log: log, reader: StatusReader(), defaults: defaults)

        let report = lab.backgroundRefreshReport()

        XCTAssertEqual(plain(report.rows[3].value), "Dec 20 at 3:12 AM")
        XCTAssertEqual(plain(report.rows[4].value), "Dec 20 at 9:30 AM")
        XCTAssertEqual(plain(report.rows[5].value), "Dec 21 at 8:05 AM, started by Birdi coming to the front")
    }

    func testTheReportShowsWhenBirdiAskedIOSAndWhatIOSAnswered() {
        let defaults = makeDefaults()
        let log = RefreshLog(defaults: defaults)
        let calendar = newYork()
        let asked = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 7, minute: 15))!
        let earliest = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 19, minute: 15))!
        let lab = makeLab(log: log, reader: StatusReader(), defaults: defaults)

        log.recordRequest(asked: asked, earliestStart: earliest, outcome: .accepted)
        var report = lab.backgroundRefreshReport()
        XCTAssertEqual(report.rows[1].label, "Last asked iOS to run a refresh")
        XCTAssertEqual(plain(report.rows[1].value), "Dec 21 at 7:15 AM, earliest start Dec 21 at 7:15 PM")
        XCTAssertEqual(report.rows[2].value, "accepted")

        log.recordRequest(asked: asked, earliestStart: earliest, outcome: .refused("iOS did not permit this request."))
        report = lab.backgroundRefreshReport()
        XCTAssertEqual(report.rows[2].value, "refused: iOS did not permit this request.")
    }

    func testTheStatusIsReadEachTimeTheReportIsBuilt() {
        let defaults = makeDefaults()
        let reader = StatusReader()
        let lab = makeLab(log: RefreshLog(defaults: defaults), reader: reader, defaults: defaults)

        XCTAssertEqual(lab.backgroundRefreshReport().rows[0].value, BackgroundRefreshAvailability.available.words)
        reader.answer = .denied
        XCTAssertEqual(lab.backgroundRefreshReport().rows[0].value, BackgroundRefreshAvailability.denied.words)
        XCTAssertEqual(reader.reads, 2)
    }
}

import BirdiCore
import BirdiShared
import SwiftData
import UserNotifications
import XCTest

@testable import Birdi

/// What one completion call saw, kept by a box the system's queue and the test can both touch.
private final class Observed: @unchecked Sendable {
    struct Call: Sendable, Equatable {
        /// True when the completion ran on the main thread.
        var onMain: Bool
        /// The result of the probe, read only when the completion ran on the main thread.
        var probe: Bool
    }

    private let lock = NSLock()
    private var storedCalls: [Call] = []

    func add(_ call: Call) {
        lock.lock()
        storedCalls.append(call)
        lock.unlock()
    }

    var calls: [Call] {
        lock.lock()
        defer { lock.unlock() }
        return storedCalls
    }
}

/// A main-actor question the completion handler asks when it runs. It is answered only when the handler is
/// on the main thread, so the answer is "was the work finished before the completion was called".
private final class Probe: @unchecked Sendable {
    private let body: @MainActor () -> Bool

    init(_ body: @escaping @MainActor () -> Bool) {
        self.body = body
    }

    func read() -> Bool {
        guard Thread.isMainThread else { return false }
        return MainActor.assumeIsolated { body() }
    }
}

/// The shape of the build 3 code: a non-isolated task awaits main-actor work and then calls the completion,
/// so the completion runs wherever the task resumes. A free function, so it has no actor of its own.
private func buildThreeShapedDelivery(completion: @escaping @Sendable () -> Void) {
    Task {
        await MainActor.run {}
        completion()
    }
}

/// The notification delegate seam (CHK-02, T-01-34): UIKit's completion handler must run on the main thread,
/// once, on every path. `UNNotificationResponse` and `UNNotification` cannot be built in a test, so these
/// tests drive `deliver` and `presentationOptions`, which the two real delegate methods call. The few lines
/// that read the system objects into `NotificationResponseInput` are checked on a device.
///
/// The clock starts Monday 2026-12-21 12:00 in New York. A weekday alarm at 07:00 with the Wake-Up Check on
/// first rings Tuesday 07:00, and the check alarm 6 minutes later (5 minute delay plus 60 seconds).
@MainActor
final class NotificationDelegateTests: XCTestCase {
    @MainActor
    private struct Rig {
        let services: AppServices
        let engine: FakeAlarmEngine
        let clock: TestClock
        let delegate: AppDelegate
        let alarm: WakeAlarm
        let ring: Date
        let checkID: UUID

        var payload: WakeUpCheckPayload { WakeUpCheckPayload(alarmID: alarm.id, originalFireDate: ring) }

        func records() throws -> [WakeRecord] {
            try services.container.mainContext.fetch(FetchDescriptor<WakeRecord>())
        }

        /// True once the check alarm was cancelled and the record says the user passed.
        func confirmed() -> Bool {
            let passed = ((try? records()) ?? []).contains { $0.wakeUpCheckPassed == true }
            return passed && engine.cancelledIDs.contains(checkID)
        }
    }

    /// 07:05 on Tuesday: the alarm rang and was stopped, and the "Are you up?" notification is on screen.
    private func makeRig() async throws -> Rig {
        var calendar = SchedulerHarness.newCalendar()
        calendar.locale = Locale(identifier: "en_US")
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let clock = TestClock(start)
        let engine = FakeAlarmEngine(authorization: .authorized)
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!,
            isPad: false,
            wakeUpNotifier: FakeWakeUpCheckNotifier(authorization: .authorized),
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

        return Rig(
            services: services,
            engine: engine,
            clock: clock,
            delegate: AppDelegate(services: services),
            alarm: alarm,
            ring: ring,
            checkID: check.alarmKitID
        )
    }

    /// What the completion handler checks when it runs on the main thread.
    private enum ProbeKind {
        /// The check was confirmed: the alarm cancelled and the record passed.
        case confirmed
        /// The "Are you up?" prompt is showing.
        case promptShown
    }

    /// Calls `deliver` from a background queue, the way the system calls the delegate, and waits for the
    /// completion. It then waits a little longer, so a second call would show up in the box.
    private func deliver(
        _ input: NotificationResponseInput,
        to rig: Rig,
        probe kind: ProbeKind = .confirmed
    ) async -> [Observed.Call] {
        let observed = Observed()
        let probe = Probe { [rig] in
            switch kind {
            case .confirmed: rig.confirmed()
            case .promptShown: rig.services.wakeUpPrompts.current != nil
            }
        }
        let delegate = rig.delegate
        DispatchQueue.global().async {
            delegate.deliver(input) {
                observed.add(Observed.Call(onMain: Thread.isMainThread, probe: probe.read()))
            }
        }
        await settle(observed)
        return observed.calls
    }

    private func settle(_ observed: Observed) async {
        var waited = 0
        while observed.calls.isEmpty, waited < 500 {
            try? await Task.sleep(for: .milliseconds(10))
            waited += 1
        }
        try? await Task.sleep(for: .milliseconds(150))
    }

    // MARK: Tracer (CHK-02)

    func testTracerImUpConfirmsTheCheckThenCompletesOnceOnTheMainThread() async throws {
        let rig = try await makeRig()
        let input = NotificationResponseInput(
            actionIdentifier: UserNotificationsCheckNotifier.imUpActionIdentifier,
            payload: rig.payload
        )

        let calls = await deliver(input, to: rig)

        XCTAssertEqual(calls.count, 1, "the completion is called exactly once")
        XCTAssertEqual(calls.first?.onMain, true, "UIKit asserts the main thread (build 3 crash)")
        XCTAssertEqual(calls.first?.probe, true, "confirm had finished when the completion ran")
        XCTAssertTrue(rig.engine.cancelledIDs.contains(rig.checkID), "the check alarm is cancelled")
        XCTAssertEqual(try rig.records().first?.wakeUpCheckPassed, true)
    }

    /// The default tap opens Birdi and shows the prompt; it confirms nothing. The rig clock is 07:05, which is
    /// the notification time, and the start of the window is inclusive.
    func testTheDefaultTapShowsThePromptConfirmsNothingAndCompletesOnceOnTheMainThread() async throws {
        let rig = try await makeRig()
        XCTAssertNil(rig.services.wakeUpPrompts.current)
        let input = NotificationResponseInput(
            actionIdentifier: UNNotificationDefaultActionIdentifier,
            payload: rig.payload
        )

        let calls = await deliver(input, to: rig, probe: .promptShown)

        XCTAssertEqual(
            calls,
            [Observed.Call(onMain: true, probe: true)],
            "the prompt was already set when the completion ran, once, on the main thread"
        )
        XCTAssertEqual(rig.services.wakeUpPrompts.current?.check.alarmID, rig.alarm.id)
        XCTAssertEqual(rig.services.wakeUpPrompts.current?.check.originalFireDate, rig.ring)
        XCTAssertFalse(rig.confirmed(), "a tap on the body confirms nothing")
        XCTAssertFalse(rig.engine.cancelledIDs.contains(rig.checkID), "the follow-up alarm is not cancelled")
        XCTAssertTrue(try rig.records().isEmpty, "no record is written")
    }

    func testAStaleDefaultTapShowsNothingAndStillCompletesOnceOnTheMainThread() async throws {
        let rig = try await makeRig()
        // 07:06:00: the follow-up alarm rings now, so the window has closed.
        rig.clock.now = rig.ring.addingTimeInterval(360)
        let input = NotificationResponseInput(
            actionIdentifier: UNNotificationDefaultActionIdentifier,
            payload: rig.payload
        )

        let calls = await deliver(input, to: rig, probe: .promptShown)

        XCTAssertEqual(calls, [Observed.Call(onMain: true, probe: false)])
        XCTAssertNil(rig.services.wakeUpPrompts.current)
        XCTAssertTrue(try rig.records().isEmpty)
        XCTAssertFalse(rig.engine.cancelledIDs.contains(rig.checkID))
    }

    // MARK: Ignored responses still complete (T-01-26)

    func testANilPayloadConfirmsNothingAndStillCompletesOnceOnTheMainThread() async throws {
        let rig = try await makeRig()
        let input = NotificationResponseInput(
            actionIdentifier: UserNotificationsCheckNotifier.imUpActionIdentifier,
            payload: nil
        )

        let calls = await deliver(input, to: rig)

        XCTAssertEqual(calls, [Observed.Call(onMain: true, probe: false)])
        XCTAssertTrue(try rig.records().isEmpty)
        XCTAssertFalse(rig.engine.cancelledIDs.contains(rig.checkID))
        XCTAssertNil(rig.services.wakeUpPrompts.current)
    }

    func testAnActionBirdiDoesNotHandleConfirmsNothingAndStillCompletes() async throws {
        let rig = try await makeRig()
        for action in [UNNotificationDismissActionIdentifier, "SOMETHING_ELSE"] {
            let input = NotificationResponseInput(actionIdentifier: action, payload: rig.payload)

            let calls = await deliver(input, to: rig)

            XCTAssertEqual(calls, [Observed.Call(onMain: true, probe: false)], action)
        }
        XCTAssertTrue(try rig.records().isEmpty)
        XCTAssertFalse(rig.engine.cancelledIDs.contains(rig.checkID))
        XCTAssertNil(rig.services.wakeUpPrompts.current)
    }

    func testAResponseForANotificationWithNoCheckPayloadConfirmsNothingAndStillCompletes() async throws {
        let rig = try await makeRig()
        let forged: [[AnyHashable: Any]] = [
            [:],
            [WakeUpCheckPayload.alarmIDKey: "not a uuid", WakeUpCheckPayload.originalFireDateKey: 1.0],
            [WakeUpCheckPayload.alarmIDKey: rig.alarm.id.uuidString],
        ]
        for userInfo in forged {
            let input = NotificationResponseInput(
                actionIdentifier: UNNotificationDefaultActionIdentifier,
                userInfo: userInfo
            )
            XCTAssertNil(input.payload)

            let calls = await deliver(input, to: rig)

            XCTAssertEqual(calls, [Observed.Call(onMain: true, probe: false)])
        }
        XCTAssertTrue(try rig.records().isEmpty)
        XCTAssertFalse(rig.engine.cancelledIDs.contains(rig.checkID))
        XCTAssertNil(rig.services.wakeUpPrompts.current)
    }

    // MARK: The input and the presentation seam

    func testTheInputReadsTheActionAndTheCheckPayloadFromUserInfo() async throws {
        let rig = try await makeRig()
        let userInfo: [AnyHashable: Any] = [
            WakeUpCheckPayload.alarmIDKey: rig.alarm.id.uuidString,
            WakeUpCheckPayload.originalFireDateKey: rig.ring.timeIntervalSince1970,
        ]

        let input = NotificationResponseInput(
            actionIdentifier: UserNotificationsCheckNotifier.imUpActionIdentifier,
            userInfo: userInfo
        )

        XCTAssertEqual(input.actionIdentifier, "IM_UP")
        XCTAssertEqual(input.payload, rig.payload)
    }

    func testPresentationOptionsAnswerBannerAndSoundOnceOnTheMainThread() async throws {
        let rig = try await makeRig()
        let answers = AnswerBox()
        let delegate = rig.delegate

        DispatchQueue.global().async {
            delegate.presentationOptions { options in
                answers.add(options: options, onMain: Thread.isMainThread)
            }
        }
        var waited = 0
        while answers.count == 0, waited < 500 {
            try? await Task.sleep(for: .milliseconds(10))
            waited += 1
        }
        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(answers.count, 1)
        XCTAssertEqual(answers.first?.options, [.banner, .list, .sound])
        XCTAssertEqual(answers.first?.onMain, true)
    }

    // MARK: Not yet (CHK-02, T-01-51)

    /// Everything a real answer would change, so a test can show a response changed none of it.
    private struct RealState: Equatable {
        var cancelled: [UUID]
        var scheduleCalls: Int
        var scheduledIDs: Set<UUID>
        var entries: [ScheduledOccurrence]
        var passes: Int
        var recordCount: Int
        var promptShowing: Bool
    }

    private func realState(_ rig: Rig) throws -> RealState {
        RealState(
            cancelled: rig.engine.cancelledIDs,
            scheduleCalls: rig.engine.scheduleCallCount,
            scheduledIDs: Set(rig.engine.scheduled.keys),
            entries: rig.services.scheduler.scheduledEntries(),
            passes: rig.services.scheduler.passCount,
            recordCount: try rig.records().count,
            promptShowing: rig.services.wakeUpPrompts.current != nil
        )
    }

    private func previewPayload(_ rig: Rig) -> WakeUpCheckPayload {
        WakeUpCheckPayload(alarmID: DiagnosticsPreview.alarmID, originalFireDate: rig.ring)
    }

    func testNotYetOnTheRealCheckChangesNothingAndCompletesOnceOnTheMainThread() async throws {
        let rig = try await makeRig()
        let before = try realState(rig)
        let input = NotificationResponseInput(
            actionIdentifier: UserNotificationsCheckNotifier.notYetActionIdentifier,
            payload: rig.payload
        )

        let calls = await deliver(input, to: rig, probe: .promptShown)

        XCTAssertEqual(calls, [Observed.Call(onMain: true, probe: false)], "once, on the main thread, no prompt")
        XCTAssertEqual(try realState(rig), before, "nothing cancelled, scheduled, written or shown")
        XCTAssertTrue(
            rig.services.scheduler.scheduledEntries().contains { $0.occurrence.kind == .wakeUpCheck },
            "the follow-up alarm stays scheduled"
        )
        XCTAssertFalse(rig.engine.cancelledIDs.contains(rig.checkID))
        XCTAssertNil(rig.services.wakeUpPrompts.current)
    }

    /// Negative control for the test above: the same payload with the default tap does show the prompt, and
    /// "I'm up" still cancels the check and writes the record, so "Not yet" differs from both.
    func testNotYetDiffersFromTheDefaultTapAndFromImUp() async throws {
        let rig = try await makeRig()
        let notYet = NotificationResponseInput(
            actionIdentifier: UserNotificationsCheckNotifier.notYetActionIdentifier,
            payload: rig.payload
        )
        _ = await deliver(notYet, to: rig)
        XCTAssertNil(rig.services.wakeUpPrompts.current)

        let tap = NotificationResponseInput(actionIdentifier: UNNotificationDefaultActionIdentifier, payload: rig.payload)
        _ = await deliver(tap, to: rig, probe: .promptShown)
        XCTAssertNotNil(rig.services.wakeUpPrompts.current, "the default tap still opens the prompt")

        let imUp = NotificationResponseInput(
            actionIdentifier: UserNotificationsCheckNotifier.imUpActionIdentifier,
            payload: rig.payload
        )
        _ = await deliver(imUp, to: rig)
        XCTAssertTrue(rig.confirmed(), "I'm up still cancels the check and writes the record")
    }

    func testNotYetWithANilOrForgedPayloadChangesNothingAndStillCompletes() async throws {
        let rig = try await makeRig()
        let before = try realState(rig)
        let nilPayload = NotificationResponseInput(
            actionIdentifier: UserNotificationsCheckNotifier.notYetActionIdentifier,
            payload: nil
        )
        let forged: [[AnyHashable: Any]] = [
            [:],
            [WakeUpCheckPayload.alarmIDKey: "not a uuid", WakeUpCheckPayload.originalFireDateKey: 1.0],
            [WakeUpCheckPayload.alarmIDKey: rig.alarm.id.uuidString],
        ]
        var inputs = [nilPayload]
        for userInfo in forged {
            inputs.append(
                NotificationResponseInput(
                    actionIdentifier: UserNotificationsCheckNotifier.notYetActionIdentifier,
                    userInfo: userInfo
                )
            )
        }

        for input in inputs {
            let calls = await deliver(input, to: rig)
            XCTAssertEqual(calls, [Observed.Call(onMain: true, probe: false)])
        }

        XCTAssertEqual(try realState(rig), before)
    }

    func testLookalikeActionIdentifiersChangeNothingAndStillComplete() async throws {
        let rig = try await makeRig()
        let before = try realState(rig)

        for action in ["not_yet", "NOT_YET ", "NOTYET", "IM_UP2"] {
            let input = NotificationResponseInput(actionIdentifier: action, payload: rig.payload)

            let calls = await deliver(input, to: rig)

            XCTAssertEqual(calls, [Observed.Call(onMain: true, probe: false)], action)
        }

        XCTAssertEqual(try realState(rig), before)
    }

    // MARK: Preview responses (T-01-49)

    func testAPreviewResponseReachesOnlyThePreviewLabAndCompletesOnceOnTheMainThread() async throws {
        let rig = try await makeRig()
        let before = try realState(rig)
        let expected: [(String, PreviewResult)] = [
            (UserNotificationsCheckNotifier.imUpActionIdentifier, .notificationImUp),
            (UserNotificationsCheckNotifier.notYetActionIdentifier, .notificationNotYet),
            (UNNotificationDefaultActionIdentifier, .notificationOpened),
        ]

        for (action, result) in expected {
            let input = NotificationResponseInput(actionIdentifier: action, payload: previewPayload(rig))
            XCTAssertTrue(input.isPreview)

            let calls = await deliver(input, to: rig, probe: .promptShown)

            XCTAssertEqual(calls, [Observed.Call(onMain: true, probe: false)], action)
            XCTAssertTrue(
                rig.services.previewLab.lastResponse?.hasSuffix(result.line) ?? false,
                "the lab holds \(result) after \(action)"
            )
            XCTAssertEqual(try realState(rig), before, "a preview response changed real state: \(action)")
        }
    }

    func testARealResponseNeverReachesThePreviewLab() async throws {
        let rig = try await makeRig()
        XCTAssertNil(rig.services.previewLab.lastResponse)
        for action in [
            UserNotificationsCheckNotifier.notYetActionIdentifier,
            UNNotificationDefaultActionIdentifier,
            UserNotificationsCheckNotifier.imUpActionIdentifier,
        ] {
            let input = NotificationResponseInput(actionIdentifier: action, payload: rig.payload)
            XCTAssertFalse(input.isPreview)

            _ = await deliver(input, to: rig)

            XCTAssertNil(rig.services.previewLab.lastResponse, action)
        }
    }

    func testTheRealConfirmIgnoresThePreviewPayload() async throws {
        let rig = try await makeRig()
        let before = try realState(rig)

        await rig.services.wakeUpChecks.confirm(previewPayload(rig))

        XCTAssertEqual(try realState(rig), before, "the sentinel is not a stored alarm, so nothing is confirmed")
        XCTAssertFalse(rig.confirmed())
    }

    // MARK: Negative control

    /// The shape of the build 3 code (a non-isolated task that awaits main-actor work and then calls the
    /// completion) calls it off the main thread in this same harness, so the main-thread assertions above can
    /// fail. This does not execute the old production code, which needs system objects a test cannot build;
    /// it shows that the harness can see the bug shape.
    func testNegativeControlACompletionAfterAwaitingMainActorWorkRunsOffTheMainThread() async {
        let observed = Observed()
        DispatchQueue.global().async {
            buildThreeShapedDelivery {
                observed.add(Observed.Call(onMain: Thread.isMainThread, probe: false))
            }
        }

        await settle(observed)

        XCTAssertEqual(observed.calls.count, 1)
        XCTAssertEqual(observed.calls.first?.onMain, false, "the build 3 shape resumes on the cooperative pool")
    }
}

/// The presentation answers, for the same reason as `Observed`.
private final class AnswerBox: @unchecked Sendable {
    struct Answer: Sendable {
        var options: UNNotificationPresentationOptions
        var onMain: Bool
    }

    private let lock = NSLock()
    private var answers: [Answer] = []

    func add(options: UNNotificationPresentationOptions, onMain: Bool) {
        lock.lock()
        answers.append(Answer(options: options, onMain: onMain))
        lock.unlock()
    }

    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return answers.count
    }

    var first: Answer? {
        lock.lock()
        defer { lock.unlock() }
        return answers.first
    }
}

import BirdiShared
import Foundation

// The seam between the scheduler and AlarmKit (SCHED-02, SCHED-07). The scheduler only ever talks to an
// `AlarmEngine`, so the whole resync flow runs in CI against `FakeAlarmEngine` without a device.

/// Where the system stands on letting Birdi schedule alarms.
enum EngineAuthorization: Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

enum AlarmEngineError: Error, Equatable {
    /// The system refused another alarm because Birdi already has the most it allows.
    case maximumLimitReached
    case notAuthorized
    case other(String)
}

/// Everything the engine needs to schedule one fixed-date alarm.
struct EngineAlarmRequest: Sendable, Equatable {
    var fireDate: Date
    var title: String
    /// Bundled tone file name. `nil` means the system default sound.
    var toneFileName: String?
    var metadata: BirdiAlarmMetadata
}

@MainActor
protocol AlarmEngine: AnyObject {
    var authorization: EngineAuthorization { get }
    func requestAuthorization() async -> EngineAuthorization
    func schedule(id: UUID, request: EngineAlarmRequest) async throws
    func cancel(id: UUID) async
    /// Stops an alarm that is ringing now. For a fixed one-shot alarm AlarmKit then deletes it, so the next
    /// resync schedules the one that replaces it.
    func stop(id: UUID) async
    /// Every alarm AlarmKit holds for Birdi. It throws when the system cannot answer, so the scheduler never
    /// mistakes "could not read" for "holds nothing" (WR-02).
    func readLiveAlarms() async throws -> [LiveAlarm]
    func authorizationChanges() -> AsyncStream<EngineAuthorization>
    func liveAlarmChanges() -> AsyncStream<[LiveAlarm]>
}

extension AlarmEngine {
    /// The live alarms, or an empty list when the read fails. For display and diagnostics only, such as the
    /// AlarmKit Lab: an empty list here cannot be told apart from "AlarmKit holds nothing". The scheduler
    /// must use `readLiveAlarms`, and a guard in `scripts/check_guards.sh` keeps it off this one.
    func liveAlarms() async -> [LiveAlarm] {
        (try? await readLiveAlarms()) ?? []
    }
}

/// One change the fake engine made, in the order it happened.
enum EngineCall: Equatable {
    case schedule(UUID, Date)
    case cancel(UUID)
    case stop(UUID)
}

/// In-memory engine used by tests and previews. It keeps its alarms in a dictionary and can be told to
/// refuse after a limit, to answer an authorization request with a chosen value, or to report an alarm
/// as alerting.
@MainActor
final class FakeAlarmEngine: AlarmEngine {
    var authorization: EngineAuthorization
    /// What `requestAuthorization()` turns the state into while it is `.notDetermined`.
    var authorizationOnRequest: EngineAuthorization = .authorized
    /// `schedule` throws `.maximumLimitReached` once this many alarms are scheduled.
    var limit: Int?
    /// Set to make every `schedule` call fail with this error (after the authorization and limit checks).
    var scheduleFailure: AlarmEngineError?
    /// Refuses single requests: a non-nil answer is thrown by that `schedule` call.
    var failureForRequest: ((EngineAlarmRequest) -> AlarmEngineError?)?
    /// Set to make `readLiveAlarms` fail with this error, like an AlarmKit list that cannot be read.
    var liveReadFailure: AlarmEngineError?
    /// Runs once, inside the next `readLiveAlarms`, to play something that happens while a pass waits for it.
    var beforeLiveRead: (() -> Void)?
    /// Runs inside every `schedule` call, to play something that happens while a pass is scheduling.
    var onSchedule: ((EngineAlarmRequest) -> Void)?
    private(set) var scheduled: [UUID: EngineAlarmRequest] = [:]
    private(set) var requestCount = 0
    private(set) var scheduleCallCount = 0
    private(set) var cancelledIDs: [UUID] = []
    private(set) var stoppedIDs: [UUID] = []
    private(set) var calls: [EngineCall] = []
    private var states: [UUID: LiveAlarmState] = [:]
    private var authorizationContinuations: [AsyncStream<EngineAuthorization>.Continuation] = []
    private var liveContinuations: [AsyncStream<[LiveAlarm]>.Continuation] = []

    init(authorization: EngineAuthorization = .authorized) {
        self.authorization = authorization
    }

    func requestAuthorization() async -> EngineAuthorization {
        requestCount += 1
        // Suspend once so callers racing for the first answer really overlap.
        await Task.yield()
        if authorization == .notDetermined {
            authorization = authorizationOnRequest
        }
        return authorization
    }

    func schedule(id: UUID, request: EngineAlarmRequest) async throws {
        scheduleCallCount += 1
        // Suspend once so a resync pass takes more than one turn of the main actor.
        await Task.yield()
        onSchedule?(request)
        guard authorization == .authorized else { throw AlarmEngineError.notAuthorized }
        if let limit, scheduled.count >= limit { throw AlarmEngineError.maximumLimitReached }
        if let scheduleFailure { throw scheduleFailure }
        if let failure = failureForRequest?(request) { throw failure }
        scheduled[id] = request
        states[id] = .scheduled
        calls.append(.schedule(id, request.fireDate))
    }

    func cancel(id: UUID) async {
        cancelledIDs.append(id)
        calls.append(.cancel(id))
        scheduled[id] = nil
        states[id] = nil
    }

    /// Like AlarmKit, a stopped one-shot alarm is gone afterwards. It does not push a live update by itself;
    /// a test calls `emitLiveAlarms()` when it wants the stream to carry the change.
    func stop(id: UUID) async {
        stoppedIDs.append(id)
        calls.append(.stop(id))
        scheduled[id] = nil
        states[id] = nil
    }

    func readLiveAlarms() async throws -> [LiveAlarm] {
        if let liveReadFailure { throw liveReadFailure }
        let pending = beforeLiveRead
        beforeLiveRead = nil
        pending?()
        return liveSnapshot()
    }

    private func liveSnapshot() -> [LiveAlarm] {
        scheduled.keys
            .map { LiveAlarm(id: $0, state: states[$0] ?? .scheduled) }
            .sorted { $0.id.uuidString < $1.id.uuidString }
    }

    func authorizationChanges() -> AsyncStream<EngineAuthorization> {
        let (stream, continuation) = AsyncStream<EngineAuthorization>.makeStream()
        authorizationContinuations.append(continuation)
        return stream
    }

    func liveAlarmChanges() -> AsyncStream<[LiveAlarm]> {
        let (stream, continuation) = AsyncStream<[LiveAlarm]>.makeStream()
        liveContinuations.append(continuation)
        return stream
    }

    // MARK: Test controls

    /// Marks a live alarm as alerting, scheduled or other.
    func setState(_ state: LiveAlarmState, for id: UUID) {
        states[id] = state
    }

    /// Adds a live alarm Birdi has no record of, like one left behind by a lost store.
    func insertUntracked(id: UUID, fireDate: Date) {
        scheduled[id] = EngineAlarmRequest(
            fireDate: fireDate,
            title: "Untracked",
            toneFileName: nil,
            metadata: BirdiAlarmMetadata()
        )
        states[id] = .scheduled
    }

    /// Pushes a new authorization value to everything observing `authorizationChanges()`.
    func emitAuthorization(_ value: EngineAuthorization) {
        authorization = value
        for continuation in authorizationContinuations { continuation.yield(value) }
    }

    /// Pushes the current live set to everything observing `liveAlarmChanges()`. A `liveReadFailure` does
    /// not silence it: the stream carries what AlarmKit pushes, not what a read returns.
    func emitLiveAlarms() async {
        let live = liveSnapshot()
        for continuation in liveContinuations { continuation.yield(live) }
    }
}

import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData

/// Why a resync is running. Only used for logging and tests today; every reason runs the same pass.
enum ResyncReason: String, Sendable {
    case launch, foreground, edit, timeZoneChange, dayChange, backgroundRefresh
    case authorizationChange, settingsChange, alarmEvent
}

/// A non-fatal problem the last pass ran into. The alarms that did get scheduled stay scheduled.
enum ResyncIssue: Equatable {
    case limitReached(scheduled: Int)
    case engine(String)
}

/// Turns the stored alarms into AlarmKit alarms (SCHED-02, SCHED-03, SCHED-06, SCHED-07, SET-01).
///
/// The rules live in BirdiCore: `desiredOccurrences` says what should be scheduled, `reconcile` says what
/// AlarmKit still holds, and `resyncPlan` diffs the two. This class only applies the diff and records
/// every change in the per-device store.
///
/// Everything runs on the main actor, and `resyncAll` is single-flight: a call made while a pass is
/// running does not start a second pass beside it. It asks for one more pass after the running one, and
/// any number of such calls share that one follow-up, so the schedule always ends up matching the data as
/// it stands when the last caller returns.
///
/// A pass only changes the schedule when it can trust what it reads (CR-01). Planning against saved alarms
/// that could not be read looks exactly like planning for a person with no alarms, and the diff then
/// cancels every real alarm. So when Birdi could not open its on-disk store (`savedAlarmsAvailable` is
/// false and the app runs from an empty in-memory fallback) a pass does nothing at all: no cancel, no
/// schedule, no orphan sweep, no store save. Alarms already held by AlarmKit keep ringing, and `pause`
/// tells Home why nothing changes. The two reads a pass depends on get the same treatment: a saved-alarm
/// read that throws and an AlarmKit read that throws (WR-02) each end the pass untouched, because a failed
/// read must never be taken for "nothing there". The next pass with working reads recovers by itself.
@MainActor
@Observable
final class AlarmScheduler {
    /// The system's answer, for the denied banner on Home (SCHED-07).
    private(set) var authorization: EngineAuthorization
    private(set) var lastIssue: ResyncIssue?
    private(set) var lastResync: Date?
    /// How many passes have run. Tests use it to prove that calls coalesce.
    private(set) var passCount = 0

    /// The Heavy Sleeper records. Nil means no backup chains and no records; plan 03-12 sets it in the app.
    @ObservationIgnored var challengeSessions: ChallengeSessionStore?
    /// Picks the photo object and the Tap seed of a new record. Tests may inject their own.
    @ObservationIgnored var randomSource: any RandomNumberGenerator = SystemRandomNumberGenerator()

    /// Why the last pass stopped without changing anything, or nil. Only the two read gates set it.
    private(set) var lastPause: ResyncPause?

    /// Why scheduling is paused right now, or nil when it is not (CR-01). Home shows it first. A store that
    /// did not open outranks everything: it holds for the whole run, whatever the last pass did.
    var pause: ResyncPause? {
        savedAlarmsAvailable ? lastPause : .storageUnavailable
    }

    /// Whether the plan includes Wake-Up Check alarms. `WakeUpCheckCoordinator.refreshAuthorization` sets it,
    /// because a check needs notification permission to be answerable (D-08).
    @ObservationIgnored var includeWakeUpChecks = false
    /// Reads the saved alarms. It throws when the store cannot be read, and a pass then pauses instead of
    /// planning against an empty list (CR-01). Tests replace it to play a failing read.
    @ObservationIgnored var readAlarms: () throws -> [WakeAlarm]
    /// Plan 01-11 supplies the occurrences the user already dealt with.
    @ObservationIgnored var handledProvider: () -> HandledOccurrences = { HandledOccurrences.none }
    /// Plan 01-15 names AlarmKit IDs the AlarmKit Lab owns, so orphan cleanup leaves them alone.
    @ObservationIgnored var orphanExclusions: () -> Set<UUID> = { [] }
    /// Plan 01-11 supplies the primaries already recorded as wake history, so a dismissal AlarmKit keeps
    /// replaying is never recorded twice (RESEARCH Pitfall 7).
    @ObservationIgnored var recordedPrimariesProvider: () -> Set<OccurrenceRef> = { [] }
    /// Plan 01-11 records dismissals and disables rung one-time alarms from the reconcile result.
    @ObservationIgnored var eventHandler: ((ReconcileResult) async -> Void)?
    /// Called with the live alarms on every AlarmKit update, before the debounce below, so the recorder can
    /// notice an alarm that is alerting even when the resync it triggers runs later.
    @ObservationIgnored var liveObserver: (([LiveAlarm]) -> Void)?
    /// A second hook on the same live stream, for Bedside Mode to notice its alarm ringing and stopping
    /// (D-12). The recorder owns `liveObserver`, so this is separate rather than shared. It runs right after
    /// `liveObserver` and before the debounce, so the entry of a ringing alarm is still in `scheduledEntries()`.
    @ObservationIgnored var ringObserver: (([LiveAlarm]) -> Void)?
    /// Called at the end of every pass with the entries the pass left in the store, so the Wake-Up Check
    /// notifications can follow the check alarms (plan 01-14). It runs inside the pass, so it must not call
    /// `resyncAll` and wait for it.
    @ObservationIgnored var afterResync: (([ScheduledOccurrence]) async -> Void)?
    /// How long `startObserving` waits after an AlarmKit change before resyncing.
    @ObservationIgnored var liveAlarmDebounce: Duration = .seconds(1)

    @ObservationIgnored private let modelContext: ModelContext
    @ObservationIgnored private let engine: any AlarmEngine
    @ObservationIgnored private let store: ScheduledOccurrenceStore
    @ObservationIgnored private let settings: DeviceSettings
    @ObservationIgnored private let catalog: SoundCatalog
    @ObservationIgnored private let policy: WindowPolicy
    /// False when the on-disk alarm store did not open and the saved alarms are not the ones in `modelContext`.
    @ObservationIgnored private let savedAlarmsAvailable: Bool
    /// The clock and calendar this scheduler plans with. `AlarmLibrary` actions read them too, so a skip or
    /// an I'm Up is judged against the same time as the resync that follows it.
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored let calendar: () -> Calendar

    @ObservationIgnored private var runningPass: Task<Void, Never>?
    @ObservationIgnored private var needsAnotherPass = false
    @ObservationIgnored private var authorizationRequest: Task<EngineAuthorization, Never>?
    @ObservationIgnored private var observers: [Task<Void, Never>] = []

    init(
        modelContext: ModelContext,
        engine: any AlarmEngine,
        store: ScheduledOccurrenceStore,
        settings: DeviceSettings,
        catalog: SoundCatalog,
        savedAlarmsAvailable: Bool = true,
        policy: WindowPolicy = .standard,
        now: @escaping () -> Date = { Date() },
        calendar: @escaping () -> Calendar = { Calendar.autoupdatingCurrent }
    ) {
        self.modelContext = modelContext
        self.engine = engine
        self.store = store
        self.settings = settings
        self.catalog = catalog
        self.savedAlarmsAvailable = savedAlarmsAvailable
        self.policy = policy
        self.now = now
        self.calendar = calendar
        self.authorization = engine.authorization
        self.readAlarms = { try modelContext.fetch(FetchDescriptor<WakeAlarm>()) }
    }

    /// True while a pass is running. The stored entries can be half written until it ends.
    var isResyncing: Bool { runningPass != nil }

    /// What this device has scheduled, as the store records it.
    func scheduledEntries() -> [ScheduledOccurrence] {
        store.load()
    }

    // MARK: Authorization (SCHED-07)

    /// Asks the system for permission the first time it is needed, which is the first alarm save.
    ///
    /// Several callers racing before the first answer share one request: the first creates it and the rest
    /// await the same result. Once the system has answered, this just reports the answer.
    @discardableResult
    func requestAuthorizationIfNeeded() async -> EngineAuthorization {
        if let pending = authorizationRequest {
            return await pending.value
        }
        guard engine.authorization == .notDetermined else {
            authorization = engine.authorization
            return authorization
        }
        let engine = self.engine
        let request = Task { @MainActor in await engine.requestAuthorization() }
        authorizationRequest = request
        let answer = await request.value
        authorization = answer
        authorizationRequest = nil
        return answer
    }

    // MARK: Ring toggle (SET-01)

    /// Changes "Ring Alarms on This Device" and resyncs. Setting the value it already has does nothing.
    func setRingAlarmsOnThisDevice(_ value: Bool) async {
        guard settings.ringAlarmsOnThisDevice != value else { return }
        settings.ringAlarmsOnThisDevice = value
        await resyncAll(reason: .settingsChange)
    }

    // MARK: Observing the system

    /// Follows AlarmKit: a newly granted permission resyncs at once, and a change in the live alarms resyncs
    /// after a short quiet period (a stopped alarm, or this class's own scheduling settling).
    func startObserving() {
        guard observers.isEmpty else { return }

        let authorizationStream = engine.authorizationChanges()
        observers.append(
            Task { [weak self] in
                for await state in authorizationStream {
                    guard let self else { return }
                    let wasAuthorized = self.authorization == .authorized
                    self.authorization = state
                    if state == .authorized, !wasAuthorized {
                        await self.resyncAll(reason: .authorizationChange)
                    }
                }
            }
        )

        let liveStream = engine.liveAlarmChanges()
        observers.append(
            Task { [weak self] in
                var pending: Task<Void, Never>?
                for await live in liveStream {
                    self?.liveObserver?(live)
                    self?.ringObserver?(live)
                    pending?.cancel()
                    guard let delay = self?.liveAlarmDebounce else { return }
                    pending = Task { [weak self] in
                        try? await Task.sleep(for: delay)
                        guard !Task.isCancelled, let self else { return }
                        await self.resyncAll(reason: .alarmEvent)
                    }
                }
                pending?.cancel()
            }
        )
    }

    func stopObserving() {
        for task in observers { task.cancel() }
        observers.removeAll()
    }

    // MARK: Resync

    /// Brings AlarmKit in line with the stored alarms.
    ///
    /// A call during a running pass marks that one more pass is needed and waits for it. The loop below
    /// clears the mark as each pass begins, so every request made before a pass starts is covered by that
    /// pass, and every request made during it gets exactly one follow-up.
    func resyncAll(reason: ResyncReason) async {
        if let running = runningPass {
            needsAnotherPass = true
            await running.value
            return
        }
        let task = Task { @MainActor [self] in
            repeat {
                needsAnotherPass = false
                await performPass(reason: reason)
            } while needsAnotherPass
            runningPass = nil
        }
        runningPass = task
        await task.value
    }

    private func performPass(reason: ResyncReason) async {
        await runPass(reason: reason)
        // Every way out of a pass, including ring-off and denied, ends here, so notifications are removed
        // when the alarms behind them are.
        await afterResync?(store.load())
    }

    private func runPass(reason: ResyncReason) async {
        passCount += 1
        authorization = engine.authorization

        // CR-01: the saved alarms in `modelContext` are an empty fallback, so nothing in this pass can be
        // trusted. This gate comes before the Ring Alarms branch on purpose: that branch cancels alarms and
        // rewrites the store too, and a paused pass does nothing at all. `performPass` still runs
        // `afterResync` afterwards. It only reads the unchanged store to keep the check notifications
        // matching the entries that still exist, so it cannot cancel an alarm.
        guard savedAlarmsAvailable else { return }

        // SET-01: with ringing off, this device's alarms are cancelled and none are scheduled. Only
        // AlarmKit and the per-device store change; the alarms themselves are never touched.
        if !settings.ringAlarmsOnThisDevice {
            // A failed AlarmKit read ends the pass before anything is cancelled or saved.
            guard await cancelAllForRingOff() else { return }
            setLastPause(nil)
            lastResync = now()
            return
        }

        // SCHED-07: without permission nothing is scheduled and nothing is shown as an error. The banner
        // on Home reads `authorization`. Nothing was read, so there is nothing to pause on.
        guard authorization == .authorized else {
            setLastPause(nil)
            lastResync = now()
            return
        }

        let passNow = now()
        let passCalendar = calendar()

        // CR-01 and WR-02: both reads must work before the pass may change anything. A pause leaves
        // `lastIssue` and `lastResync` as they were.
        var alarms: [WakeAlarm]
        do {
            alarms = try readAlarms()
        } catch {
            setLastPause(.fetchFailed)
            return
        }
        var specs = alarms.map(\.spec)
        let live: [LiveAlarm]
        do {
            live = try await engine.readLiveAlarms()
        } catch {
            setLastPause(.alarmKitReadFailed)
            return
        }
        setLastPause(nil)
        lastIssue = nil
        let result = reconcile(
            scheduled: store.load(),
            live: live,
            specs: specs,
            now: passNow,
            recordedPrimaries: recordedPrimariesProvider(),
            resolvedWakeUpChecks: handledProvider().resolvedWakeUpChecks
        )

        // The handler records dismissals and switches off one-time alarms that rang, so read the alarms
        // again before deciding what should be scheduled.
        if let eventHandler {
            await eventHandler(result)
            // The handler is idempotent, so ending the pass here is safe: the next pass starts again.
            do {
                alarms = try readAlarms()
            } catch {
                setLastPause(.fetchFailed)
                return
            }
            specs = alarms.map(\.spec)
        }

        let handled = handledProvider()
        let desired = desiredOccurrences(
            specs: specs,
            now: passNow,
            calendar: passCalendar,
            policy: policy,
            handled: handled,
            includeWakeUpChecks: includeWakeUpChecks
        )
        var plan = resyncPlan(desired: desired, scheduled: result.future)

        // A Wake-Up Check is scheduled ahead of time and has to survive the ring that precedes it.
        // `desiredOccurrences` only builds checks for primaries that have not fired yet, so once the
        // primary has rung the check is no longer "desired" and the diff would cancel it before it could
        // ring. Keep it while the alarm still has the check on and the check has no answer.
        if includeWakeUpChecks {
            let checkSpecs = Dictionary(specs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            plan.toCancel.removeAll { entry in
                let occurrence = entry.occurrence
                return occurrence.kind == .wakeUpCheck
                    && occurrence.originalFireDate <= passNow
                    && checkSpecs[occurrence.alarmID]?.wakeUpCheckEnabled == true
                    && !handled.resolvedWakeUpChecks.contains(occurrence.ref)
            }
        }

        // What the store should hold: everything still live, minus what gets cancelled below. Protected
        // entries (alerting or already due) are never part of the plan, so they are never cancelled.
        var entries = result.protected + result.future
        var cancelled = Set<UUID>()

        for entry in plan.toCancel {
            await engine.cancel(id: entry.alarmKitID)
            cancelled.insert(entry.alarmKitID)
            entries.removeAll { $0.alarmKitID == entry.alarmKitID }
            store.save(entries)
        }

        // The store is the source of truth for what Birdi owns, so a live alarm it does not list is an
        // orphan (a lost or corrupt store, a crash between schedule and save). Cancelling orphans before
        // scheduling also frees their slots under AlarmKit's limit.
        let tracked = Set(entries.map(\.alarmKitID))
        let excluded = orphanExclusions()
        for liveAlarm in live
        where liveAlarm.state != .alerting
            && !tracked.contains(liveAlarm.id)
            && !excluded.contains(liveAlarm.id)
            && !cancelled.contains(liveAlarm.id)
        {
            await engine.cancel(id: liveAlarm.id)
        }

        let alarmsByID = Dictionary(alarms.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let specsByID = Dictionary(specs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for occurrence in plan.toSchedule {
            let request = makeRequest(
                for: occurrence,
                alarm: alarmsByID[occurrence.alarmID],
                spec: specsByID[occurrence.alarmID]
            )
            let id = UUID()
            do {
                try await engine.schedule(id: id, request: request)
                entries.append(ScheduledOccurrence(alarmKitID: id, occurrence: occurrence))
                store.save(entries)
            } catch AlarmEngineError.maximumLimitReached {
                // Keep what is already scheduled (the nearest first) and stop adding more.
                lastIssue = .limitReached(scheduled: entries.count)
                break
            } catch AlarmEngineError.notAuthorized {
                authorization = .denied
                break
            } catch {
                lastIssue = .engine(String(describing: error))
            }
        }

        store.save(entries)
        authorization = engine.authorization
        lastResync = now()
    }

    /// Ring Alarms on This Device is off: cancel everything this device holds except an alert that is
    /// ringing right now, and drop it from the store. Returns false, having changed nothing, when AlarmKit's
    /// list could not be read.
    private func cancelAllForRingOff() async -> Bool {
        let live: [LiveAlarm]
        do {
            live = try await engine.readLiveAlarms()
        } catch {
            setLastPause(.alarmKitReadFailed)
            return false
        }
        let alerting = Set(live.filter { $0.state == .alerting }.map(\.id))
        let excluded = orphanExclusions()
        let stored = store.load()
        let storedIDs = Set(stored.map(\.alarmKitID))

        var remaining = stored.filter { alerting.contains($0.alarmKitID) }
        for entry in stored where !alerting.contains(entry.alarmKitID) {
            await engine.cancel(id: entry.alarmKitID)
        }
        for liveAlarm in live
        where liveAlarm.state != .alerting
            && !storedIDs.contains(liveAlarm.id)
            && !excluded.contains(liveAlarm.id)
        {
            await engine.cancel(id: liveAlarm.id)
        }
        remaining.sort { $0.occurrence.fireDate < $1.occurrence.fireDate }
        store.save(remaining)
        return true
    }

    // MARK: Helpers

    /// Changes `lastPause` only when the value differs, so the banner does not redraw on every pass.
    private func setLastPause(_ value: ResyncPause?) {
        if lastPause != value { lastPause = value }
    }

    /// Title, tone and Lock Screen metadata for one occurrence. A tone the catalog does not know leaves
    /// `toneFileName` nil, so the alarm rings with the system sound instead of not being scheduled.
    private func makeRequest(for occurrence: Occurrence, alarm: WakeAlarm?, spec: AlarmSpec?) -> EngineAlarmRequest {
        let label = alarm?.label ?? ""
        let toneFileName = spec.flatMap { catalog.alarmToneFileName(for: $0.toneID) }

        if occurrence.kind == .wakeUpCheck {
            let title = "Wake-Up Check"
            return EngineAlarmRequest(
                fireDate: occurrence.fireDate,
                title: title,
                toneFileName: toneFileName,
                metadata: BirdiAlarmMetadata(label: title, sunriseTime: nil, hasChallenge: false)
            )
        }

        var sunriseTime: Date?
        if let spec, spec.sunriseEnabled {
            sunriseTime = occurrence.fireDate.addingTimeInterval(-Double(spec.sunriseDurationMinutes) * 60)
        }
        return EngineAlarmRequest(
            fireDate: occurrence.fireDate,
            title: AlarmDisplay.title(label: label),
            toneFileName: toneFileName,
            metadata: BirdiAlarmMetadata(
                label: label,
                sunriseTime: sunriseTime,
                hasChallenge: alarm?.heavySleeper.isEnabled ?? false
            )
        )
    }
}

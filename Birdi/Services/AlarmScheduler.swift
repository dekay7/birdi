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

    // MARK: Removing one check

    /// Takes one check alarm of a Heavy Sleeper occurrence away and leaves records and backups right.
    /// For a check that has to go outside the plan of a pass. Call it from `afterResync` or from where no pass
    /// is running.
    func removeCheck(_ entry: ScheduledOccurrence) async {
        await engine.cancel(id: entry.alarmKitID)
        var entries = store.load()
        entries.removeAll { $0.alarmKitID == entry.alarmKitID }
        store.save(entries)

        let time = now()
        matchRecords(at: time)
        guard let challengeSessions, let records = try? challengeSessions.load() else { return }
        let ref = entry.occurrence.ref
        let others = entries.filter { $0.occurrence.kind != .backup }.map(\.occurrence.fireDate)
        let wanted = BackupChain.backups(
            for: records.compactMap { chainSource($0, now: time) }, others: others, now: time
        ).filter { $0.ref == ref }
        let wantedKeys = Set(wanted.map(\.key))

        for stale in entries
        where stale.occurrence.kind == .backup && stale.occurrence.ref == ref && stale.occurrence.fireDate > time
            && !wantedKeys.contains(stale.occurrence.key)
        {
            await engine.cancel(id: stale.alarmKitID)
            entries.removeAll { $0.alarmKitID == stale.alarmKitID }
            store.save(entries)
        }

        // Without the saved alarms a new backup would lose its title and tone, so the next pass adds it.
        guard let alarms = try? readAlarms(), let alarm = alarms.first(where: { $0.id == ref.alarmID }) else {
            return
        }
        let held = Set(entries.map(\.occurrence.key))
        for occurrence in wanted where !held.contains(occurrence.key) {
            let outcome = await add(occurrence, alarm: alarm, spec: alarm.spec, entries: &entries, now: time)
            if outcome == .full { return }
        }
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
        let startedAt = now()
        await runPass(reason: reason)
        // The one place for this rule: the store says what is really scheduled, however the pass ended.
        matchRecords(at: startedAt)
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
        // A Wake-Up Check is scheduled ahead of time and has to survive the ring that precedes it.
        // `desiredOccurrences` only builds checks for primaries that have not fired yet, so once the
        // primary has rung the check is no longer "desired" and the diff would cancel it before it could
        // ring. Keep it while the alarm still has the check on and the check has no answer.
        var retained: [ScheduledOccurrence] = []
        if includeWakeUpChecks {
            let checkSpecs = Dictionary(specs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            retained = result.future.filter { entry in
                let occurrence = entry.occurrence
                return occurrence.kind == .wakeUpCheck
                    && occurrence.originalFireDate <= passNow
                    && checkSpecs[occurrence.alarmID]?.wakeUpCheckEnabled == true
                    && !handled.resolvedWakeUpChecks.contains(occurrence.ref)
            }
        }

        let alarmsByID = Dictionary(alarms.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let specsByID = Dictionary(specs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let inputs = ChainInputs(
            desired: desired, retained: retained, result: result, alarms: alarmsByID, specs: specsByID, now: passNow)
        // Nil when the records cannot be read: then no backup is planned and none is cancelled (T-03-16).
        let backups = planChains(inputs)

        let wanted = desired + (backups ?? [])
        var signatures: [OccurrenceKey: String] = [:]
        for occurrence in wanted {
            let alarm = alarmsByID[occurrence.alarmID]
            let spec = specsByID[occurrence.alarmID]
            let request = makeRequest(for: occurrence, alarm: alarm, spec: spec)
            signatures[occurrence.key] = signature(of: request, alarm: alarm, spec: spec)
        }
        var plan = resyncPlan(desired: wanted, scheduled: result.future, signatures: signatures, now: passNow)
        let retainedIDs = Set(retained.map(\.alarmKitID))
        plan.toCancel.removeAll {
            retainedIDs.contains($0.alarmKitID) || (backups == nil && $0.occurrence.kind == .backup)
        }
        if backups == nil { lastIssue = .engine("The challenge records could not be read.") }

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

        // New alarms first, then the outdated ones, then the backups.
        let firstBackup = plan.toSchedule.firstIndex { $0.kind == .backup } ?? plan.toSchedule.endIndex
        var queue: [(occurrence: Occurrence, old: ScheduledOccurrence?)] =
            plan.toSchedule[..<firstBackup].map { ($0, nil) }
        queue += plan.toReplace.filter { $0.occurrence.kind != .backup }.map { ($0.occurrence, $0) }
        queue += plan.toReplace.filter { $0.occurrence.kind == .backup }.map { ($0.occurrence, $0) }
        queue += plan.toSchedule[firstBackup...].map { ($0, nil) }

        for (occurrence, old) in queue {
            // The challenge may have been finished, or a slot cancelled, while this loop was waiting.
            if occurrence.kind == .backup, !isStillWanted(occurrence, now: passNow) { continue }
            let outcome = await add(
                occurrence, alarm: alarmsByID[occurrence.alarmID], spec: specsByID[occurrence.alarmID],
                entries: &entries, now: passNow)
            if outcome == .full { break }
            // The new alarm is in place, so the old one can go: at no moment is there none (T-03-17).
            if outcome == .added, let old {
                await engine.cancel(id: old.alarmKitID)
                entries.removeAll { $0.alarmKitID == old.alarmKitID }
                store.save(entries)
            }
        }

        store.save(entries)
        // Unreadable records are replaced by what the alarms and the schedule say.
        if backups == nil, let challengeSessions {
            challengeSessions.save(syncedRecords([], inputs))
        }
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

    // MARK: Scheduling one alarm

    private enum AddOutcome {
        case added, refused
        /// Nothing more can be added.
        case full
    }

    /// Schedules one occurrence and records it.
    private func add(
        _ occurrence: Occurrence, alarm: WakeAlarm?, spec: AlarmSpec?, entries: inout [ScheduledOccurrence], now: Date
    ) async -> AddOutcome {
        let request = makeRequest(for: occurrence, alarm: alarm, spec: spec)
        let id = UUID()
        while true {
            do {
                try await engine.schedule(id: id, request: request)
                entries.append(
                    ScheduledOccurrence(
                        alarmKitID: id, occurrence: occurrence,
                        signature: signature(of: request, alarm: alarm, spec: spec)))
                store.save(entries)
                return .added
            } catch AlarmEngineError.maximumLimitReached {
                // Backups never take the room of an alarm: the last one of a chain that has not started
                // goes, and the alarm is tried again.
                if occurrence.kind != .backup, let spare = spareBackup(in: entries, now: now) {
                    await engine.cancel(id: spare.alarmKitID)
                    entries.removeAll { $0.alarmKitID == spare.alarmKitID }
                    store.save(entries)
                    continue
                }
                // Keep what is already scheduled (the nearest first) and stop adding more.
                lastIssue = .limitReached(scheduled: entries.count)
                return .full
            } catch AlarmEngineError.notAuthorized {
                authorization = .denied
                return .full
            } catch {
                lastIssue = .engine(String(describing: error))
                return .refused
            }
        }
    }

    private func spareBackup(in entries: [ScheduledOccurrence], now: Date) -> ScheduledOccurrence? {
        entries
            .filter { $0.occurrence.kind == .backup && $0.occurrence.originalFireDate > now }
            .max { $0.occurrence.fireDate < $1.occurrence.fireDate }
    }

    // MARK: Backup chains and challenge records (HS-09, HS-12)

    /// What one pass knows when it decides about records and chains.
    private struct ChainInputs {
        var desired: [Occurrence]
        var retained: [ScheduledOccurrence]
        var result: ReconcileResult
        var alarms: [UUID: WakeAlarm]
        var specs: [UUID: AlarmSpec]
        var now: Date

        /// Everything that rings or will ring, apart from the backups still to be decided.
        var kept: [Occurrence] {
            desired + retained.map(\.occurrence) + result.protected.map(\.occurrence)
        }
    }

    /// Brings the records in step with the plan and returns the backups that should exist, or nil when the
    /// records cannot be read. Load, sync and save happen without suspending, because the challenge changes
    /// the records too.
    private func planChains(_ inputs: ChainInputs) -> [Occurrence]? {
        guard let challengeSessions else { return [] }
        guard let records = try? challengeSessions.load() else { return nil }
        let sessions = syncedRecords(records, inputs)
        if sessions != records { challengeSessions.save(sessions) }
        return BackupChain.backups(
            for: sessions.compactMap { chainSource($0, now: inputs.now) }, others: inputs.kept.map(\.fireDate),
            now: inputs.now)
    }

    private func syncedRecords(_ records: [ChallengeSession], _ inputs: ChainInputs) -> [ChallengeSession] {
        let now = inputs.now
        var checkTimes: [OccurrenceRef: Date] = [:]
        for occurrence in inputs.kept where occurrence.kind == .wakeUpCheck {
            checkTimes[occurrence.ref] = occurrence.fireDate
        }
        func heavy(_ ref: OccurrenceRef) -> HeavyOccurrence {
            HeavyOccurrence(
                ref: ref, label: inputs.alarms[ref.alarmID]?.label ?? "",
                config: inputs.alarms[ref.alarmID]?.heavySleeper.normalized() ?? HeavySleeperConfig(),
                checkAt: checkTimes[ref])
        }

        let upcoming = inputs.desired
            .filter { $0.kind == .primary && inputs.specs[$0.alarmID]?.heavySleeperEnabled == true }
            .map { heavy($0.ref) }
        // Ringing: an alarm that began to ring during this pass, or one inside its 30 minutes that still has
        // live alarms. A stored entry without a live alarm does not count. Either counts only if a record
        // exists or it was scheduled with the challenge, whatever is saved now.
        let running = inputs.result.future.filter {
            let start = $0.occurrence.originalFireDate
            return start <= now && now < start.addingTimeInterval(ChallengeSession.ringWindow)
        }
        let known = Set(records.map(\.ref))
        let ringing = (inputs.result.protected + running)
            .filter { known.contains($0.occurrence.ref) || $0.wasScheduledWithChallenge }
            .map { heavy($0.occurrence.ref) }

        let sessions = ChallengeSessions.synced(
            existing: records, upcoming: upcoming, ringingRefs: ringing, now: now, using: &randomSource)
        // The backups of the last pass do not count here: they must not keep a deleted alarm alive.
        return ChallengeSessions.matched(sessions, to: inputs.kept, canRing: true, now: now)
    }

    /// Reads the record again right before a backup is scheduled.
    private func isStillWanted(_ backup: Occurrence, now: Date) -> Bool {
        guard let challengeSessions, let records = try? challengeSessions.load(),
            let session = records.first(where: { $0.ref == backup.ref }),
            let source = chainSource(session, now: now)
        else { return false }
        return backup.fireDate > source.startAfter
            && !source.cancelled.contains {
                abs($0.timeIntervalSince(backup.fireDate)) < BackupChain.collisionDistance
            }
    }

    /// Nil when the record needs no backups: finished with no Wake-Up Check to come, or past its deadline.
    private func chainSource(_ session: ChallengeSession, now: Date) -> ChainSource? {
        guard now < session.deadline else { return nil }
        var startAfter = session.alarmTime
        if let completedAt = session.completedAt {
            guard let checkAt = session.checkAt, completedAt < checkAt else { return nil }
            startAfter = checkAt
        }
        return ChainSource(
            ref: session.ref, startAfter: startAfter, cancelled: session.cancelledSlots,
            isActive: session.isActive(now: now))
    }

    /// After a pass a record stays only if something of its occurrence rings or will ring here.
    private func matchRecords(at time: Date) {
        guard let challengeSessions, let records = try? challengeSessions.load() else { return }
        let matched = ChallengeSessions.matched(
            records, to: store.load().map(\.occurrence), canRing: authorization != .denied, now: time)
        if matched != records { challengeSessions.save(matched) }
    }

    private func signature(of request: EngineAlarmRequest, alarm: WakeAlarm?, spec: AlarmSpec?) -> String {
        alarmSignature(
            label: alarm?.label ?? "", toneID: spec?.toneID ?? "",
            sunriseMinutes: request.metadata.sunriseTime == nil ? nil : spec?.sunriseDurationMinutes,
            hasChallenge: request.metadata.hasChallenge)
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
                metadata: BirdiAlarmMetadata(
                    label: title, sunriseTime: nil,
                    hasChallenge: challengeSessions != nil && alarm?.heavySleeper.isEnabled == true)
            )
        }

        var sunriseTime: Date?
        if let spec, spec.sunriseEnabled {
            sunriseTime = occurrence.originalFireDate.addingTimeInterval(-Double(spec.sunriseDurationMinutes) * 60)
        }
        return EngineAlarmRequest(
            fireDate: occurrence.fireDate,
            title: AlarmDisplay.title(label: label),
            toneFileName: toneFileName,
            metadata: BirdiAlarmMetadata(
                label: label,
                sunriseTime: sunriseTime,
                hasChallenge: occurrence.kind == .backup || alarm?.heavySleeper.isEnabled == true
            )
        )
    }
}

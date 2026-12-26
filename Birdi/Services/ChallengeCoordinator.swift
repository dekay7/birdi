import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData
import SwiftUI

/// What the challenge route shows.
enum ChallengeScreen: Equatable {
    case challenge(ChallengeSession)
    case done(ChallengeResult)
    case ended(hasOtherAlarm: Bool)
}

struct ChallengeResult: Equatable {
    /// Birdi will still ask "Are you up?".
    var hasCheckAhead: Bool
    /// Set when the challenge was finished before the alarm rang.
    var earlyAlarmTime: Date?
}

/// The one place that decides which challenge screen shows, and carries it out (HS-02, HS-09, HS-13, HS-14).
///
/// Everything follows from the stored records and the scheduler's clock, so Stop on the Lock Screen, a
/// force-quit and a second alarm all end in the same place. `evaluate` never awaits. In the foreground a ring
/// goes on until the user taps Start challenge (T-03-21); only the user opening Birdi opens the challenge by
/// itself (D-02).
@MainActor
@Observable
final class ChallengeCoordinator {
    private(set) var screen: ChallengeScreen?
    /// A Birdi alarm is alerting now.
    private(set) var isRinging = false
    /// The screen was opened by the alert button or a cold launch, so it must not fade in over Home.
    private(set) var opensWithoutFade = false

    @ObservationIgnored private weak var services: AppServices?
    @ObservationIgnored private let store: ChallengeSessionStore
    @ObservationIgnored private let environment: ChallengeEnvironment
    @ObservationIgnored private let display: any ScreenControlling
    @ObservationIgnored private let launch: ChallengeLaunch
    @ObservationIgnored private var seenRequests = 0
    /// True for a cold launch and after the background, and used up by the next active scene. Control Center
    /// and call banners only make the scene inactive, so they are not the user opening Birdi.
    @ObservationIgnored private var wasInBackground = true
    /// Alarms are only stopped while Birdi is on screen.
    @ObservationIgnored private var isSceneActive = false
    @ObservationIgnored private var tickTask: Task<Void, Never>?

    init(
        services: AppServices,
        store: ChallengeSessionStore,
        environment: ChallengeEnvironment,
        display: any ScreenControlling,
        launch: ChallengeLaunch
    ) {
        self.services = services
        self.store = store
        self.environment = environment
        self.display = display
        self.launch = launch
    }

    /// True while a challenge needs the screen to stay on.
    var needsScreen: Bool {
        guard isSceneActive else { return false }
        switch screen {
        case .challenge, .done: return true
        case .ended, nil: return false
        }
    }

    /// The unfinished challenge of this occurrence, if there is one.
    func session(for ref: OccurrenceRef) -> ChallengeSession? {
        guard let services else { return nil }
        let now = services.scheduler.now()
        return records().first { $0.ref == ref && $0.isActive(now: now) }
    }

    /// An alarm cannot be changed while it has an unfinished challenge (D-05).
    func isLocked(alarmID: UUID) -> Bool {
        guard let services else { return false }
        return ChallengeSessions.isLocked(alarmID: alarmID, in: records(), now: services.scheduler.now())
    }

    /// A backup that will not ring, or no longer matters: its slot was cancelled or its challenge is finished.
    func isSilent(_ entry: ScheduledOccurrence) -> Bool {
        !silentIDs(in: [entry]).isEmpty
    }

    /// The same for a list, with one read of the records.
    func silentIDs(in entries: [ScheduledOccurrence]) -> Set<UUID> {
        []
    }

    // MARK: Which screen (HS-14)

    /// Brings the screen in line with the records. It is the only place that opens or replaces a challenge.
    /// `opening` means the user is opening Birdi.
    func evaluate(opening: Bool = false) {
        guard let services else { return }
        var requested = false
        if launch.requestCount != seenRequests {
            seenRequests = launch.requestCount
            // The id is only a hint: the records decide what appears.
            _ = launch.take()
            requested = true
        }
        let now = services.scheduler.now()
        var showing: OccurrenceRef?
        if case .challenge(let shown)? = screen { showing = shown.ref }
        let active = ChallengeSessions.active(records(), now: now, showing: showing)

        if case .challenge(let shown)? = screen {
            if let active {
                if active != shown { screen = .challenge(active) }
            } else if now >= shown.deadline {
                screen = .ended(hasOtherAlarm: hasAlarmAhead(after: now))
                isRinging = false
            } else {
                close()
            }
        }

        if opening || requested, let active {
            open(active, withoutFade: true)
        }
        updateScreenHold()
    }

    /// Start challenge on the ringing screen. The tap shows that Birdi is on screen.
    func startChallenge() {
        isSceneActive = true
        ringEnded()
    }

    /// The ring of an unfinished challenge ended. The challenge takes over, also off screen, where it stops and
    /// holds nothing.
    func ringEnded() {
        guard let services else { return }
        let records = records()
        guard let active = ChallengeSessions.active(records, now: services.scheduler.now(), showing: nil) else {
            return
        }
        open(active, withoutFade: false)
        updateScreenHold()
    }

    /// Opening silences the ring and the pre-alarm sound (D-02). It is not progress (D-03).
    private func open(_ active: ChallengeSession, withoutFade: Bool) {
        guard let services else { return }
        var session = active
        session.startCheckRoundIfNeeded(now: services.scheduler.now())
        if session != active { save(session) }
        if case .challenge? = screen {
        } else {
            opensWithoutFade = withoutFade
        }
        screen = .challenge(session)
        services.bedside.showChallenge()
        if isSceneActive { silenceRing() }
    }

    // MARK: Attempts (D-01, D-03)

    /// A real attempt. Only this raises the count.
    func attempt(adding: Int = 1) {
        guard let services, case .challenge(let shown)? = screen else { return }
        isSceneActive = true
        let now = services.scheduler.now()
        var session = records().first { $0.ref == shown.ref } ?? shown
        let reached = session.attempt(adding: adding, now: now)
        // Saved at once: a crash at 49 of 50 must not start over.
        save(session)
        guard now < session.deadline else {
            evaluate()
            return
        }
        if reached {
            finish(session)
            return
        }
        screen = .challenge(session)
        if isRinging { silenceRing() }
        cancelNextBackup()
    }

    /// Something that shows the user is busy without counting.
    func noteProgress() {
        change { session, now in session.noteProgress(now: now) }
        cancelNextBackup()
    }

    func switchToTap(_ reason: ChallengeSwitchReason) {
        change { session, _ in session.switchToTap(reason) }
    }

    private func change(_ apply: (inout ChallengeSession, Date) -> Void) {
        guard let services, case .challenge(let shown)? = screen else { return }
        var session = records().first { $0.ref == shown.ref } ?? shown
        apply(&session, services.scheduler.now())
        save(session)
        screen = .challenge(session)
    }

    // MARK: Finishing (HS-02, HS-09)

    /// Completes every unfinished challenge whose alarm has rung, so a second alarm ends with this one.
    private func finish(_ finished: ChallengeSession) {
        guard let services else { return }
        let type = finished.type
        let now = services.scheduler.now()
        var all = records()
        var refs: Set<OccurrenceRef> = []
        for index in all.indices where all[index].isActive(now: now) {
            all[index].complete(now: now)
            refs.insert(all[index].ref)
        }
        store.save(all)
        // Before the first suspension, so the recorder finds these rows and adds none.
        record(refs, type: type, at: now)

        let done = all.filter { refs.contains($0.ref) }
        screen = .done(
            ChallengeResult(
                hasCheckAhead: done.contains { ($0.checkAt ?? .distantPast) > now },
                earlyAlarmTime: finished.alarmTime > now ? finished.alarmTime : nil))
        isRinging = false
        stopTicking()

        let ids = birdiAlarmIDs()
        let backups = services.scheduler.scheduledEntries().filter {
            $0.occurrence.kind == .backup && refs.contains($0.occurrence.ref) && $0.occurrence.fireDate > now
        }
        // The task holds the whole graph: the pass needs the store behind the scheduler's context.
        Task {
            let engine = services.engine
            for alarm in await engine.liveAlarms() where alarm.state == .alerting && ids.contains(alarm.id) {
                await engine.stop(id: alarm.id)
            }
            for entry in backups {
                await engine.cancel(id: entry.alarmKitID)
            }
            await services.scheduler.resyncAll(reason: .alarmEvent)
        }
    }

    private func record(_ refs: Set<OccurrenceRef>, type: ChallengeType, at time: Date) {
        guard let services else { return }
        let context = services.container.mainContext
        for ref in refs {
            let found = (try? context.fetch(
                WakeRecord.matching(alarmID: ref.alarmID, scheduledTime: ref.originalFireDate)
            ))?.first
            if let found {
                found.challengeCompleted = type
                found.dismissedTime = time
            } else {
                context.insert(
                    WakeRecord(
                        alarmID: ref.alarmID, scheduledTime: ref.originalFireDate, dismissedTime: time,
                        dismissedEarly: false, challengeCompleted: type))
            }
        }
        // A failed save leaves the rows in the context, where the next save writes them.
        try? context.save()
    }

    /// Leaves the done or end screen.
    func closeResult() {
        switch screen {
        case .done, .ended:
            close()
            services?.bedside.endAfterChallenge()
            updateScreenHold()
        case .challenge, nil:
            break
        }
    }

    private func close() {
        screen = nil
        stopTicking()
        services?.bedside.hideChallenge()
    }

    // MARK: Ringing

    /// Stops every alerting Birdi alarm. It does not count as progress.
    func silenceRing() {
        guard let services else { return }
        isRinging = false
        services.bedside.session?.stopAudio()
        let engine = services.engine
        let ids = birdiAlarmIDs()
        Task {
            for alarm in await engine.liveAlarms() where alarm.state == .alerting && ids.contains(alarm.id) {
                await engine.stop(id: alarm.id)
            }
        }
    }

    /// Follows AlarmKit's live alarms, through the scheduler's `ringObserver`.
    func handleLive(_ live: [LiveAlarm]) {
        let ids = birdiAlarmIDs()
        isRinging = live.contains { $0.state == .alerting && ids.contains($0.id) }
    }

    // MARK: Scene and tick

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background:
            wasInBackground = true
            isSceneActive = false
            stopTicking()
            updateScreenHold()
        case .active:
            let opening = wasInBackground
            wasInBackground = false
            isSceneActive = true
            evaluate(opening: opening)
        default:
            break
        }
    }

    /// Once a second while the challenge is on screen: the deadline and the next backup.
    func tick() {}

    /// Cancels the next backup when it is due within the lead time and the user was just busy (D-01). Only ever
    /// the next one, so someone who falls asleep again is still woken (T-03-22).
    private func cancelNextBackup() {}

    private func isSameSlot(_ a: Date, _ b: Date) -> Bool {
        abs(a.timeIntervalSince(b)) < BackupChain.collisionDistance
    }

    /// Keeps auto-lock off and the loop running exactly while a challenge needs them.
    private func updateScreenHold() {}

    private func startTicking() {
        guard tickTask == nil else { return }
        let sleep = environment.tickSleep
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                await sleep(1)
                guard !Task.isCancelled, let self else { return }
                self.tick()
            }
        }
    }

    private func stopTicking() {
        tickTask?.cancel()
        tickTask = nil
    }

    // MARK: Data

    /// The records, or none while Birdi may not ring alarms: then nothing rang, so nothing is unfinished
    /// (HS-14). The resync that follows removes them.
    private func records() -> [ChallengeSession] {
        guard let services, services.engine.authorization != .denied else { return [] }
        return (try? store.load()) ?? []
    }

    private func save(_ session: ChallengeSession) {
        store.update(session.ref) { $0 = session }
    }

    /// The AlarmKit ids of Birdi's own scheduled alarms, without the AlarmKit Lab's.
    private func birdiAlarmIDs() -> Set<UUID> {
        guard let services else { return [] }
        return Set(services.scheduler.scheduledEntries().map(\.alarmKitID)).subtracting(services.labRegistry.ids)
    }

    private func hasAlarmAhead(after now: Date) -> Bool {
        services?.scheduler.scheduledEntries().contains {
            $0.occurrence.kind == .primary && $0.occurrence.fireDate > now
        } ?? false
    }
}

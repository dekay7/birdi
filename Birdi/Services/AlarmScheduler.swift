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

/// Turns the stored alarms into AlarmKit alarms (SCHED-02, SCHED-03, SCHED-06).
///
/// The rules live in BirdiCore: `desiredOccurrences` says what should be scheduled, `reconcile` says what
/// AlarmKit still holds, and `resyncPlan` diffs the two. This class only applies the diff and records
/// every change in the per-device store.
@MainActor
@Observable
final class AlarmScheduler {
    private(set) var authorization: EngineAuthorization
    private(set) var lastIssue: ResyncIssue?
    private(set) var lastResync: Date?

    /// Plan 01-14 turns this on once Wake-Up Check scheduling exists.
    @ObservationIgnored var includeWakeUpChecks = false
    /// Plan 01-11 supplies the occurrences the user already dealt with.
    @ObservationIgnored var handledProvider: () -> HandledOccurrences = { HandledOccurrences.none }
    /// Plan 01-15 names AlarmKit IDs the AlarmKit Lab owns, so orphan cleanup leaves them alone.
    @ObservationIgnored var orphanExclusions: () -> Set<UUID> = { [] }
    /// Plan 01-11 records dismissals and disables rung one-time alarms from the reconcile result.
    @ObservationIgnored var eventHandler: ((ReconcileResult) async -> Void)?

    @ObservationIgnored private let modelContext: ModelContext
    @ObservationIgnored private let engine: any AlarmEngine
    @ObservationIgnored private let store: ScheduledOccurrenceStore
    @ObservationIgnored private let settings: DeviceSettings
    @ObservationIgnored private let catalog: SoundCatalog
    @ObservationIgnored private let policy: WindowPolicy
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar

    init(
        modelContext: ModelContext,
        engine: any AlarmEngine,
        store: ScheduledOccurrenceStore,
        settings: DeviceSettings,
        catalog: SoundCatalog,
        policy: WindowPolicy = .standard,
        now: @escaping () -> Date = { Date() },
        calendar: @escaping () -> Calendar = { Calendar.autoupdatingCurrent }
    ) {
        self.modelContext = modelContext
        self.engine = engine
        self.store = store
        self.settings = settings
        self.catalog = catalog
        self.policy = policy
        self.now = now
        self.calendar = calendar
        self.authorization = engine.authorization
    }

    /// What this device has scheduled, as the store records it.
    func scheduledEntries() -> [ScheduledOccurrence] {
        store.load()
    }

    /// Brings AlarmKit in line with the stored alarms.
    func resyncAll(reason: ResyncReason) async {
        await performPass(reason: reason)
    }

    // MARK: One pass

    private func performPass(reason: ResyncReason) async {
        authorization = engine.authorization
        lastIssue = nil
        let passNow = now()
        let passCalendar = calendar()

        let alarms = fetchAlarms()
        let specs = alarms.map(\.spec)
        let live = await engine.liveAlarms()
        let result = reconcile(
            scheduled: store.load(),
            live: live,
            specs: specs,
            now: passNow,
            recordedPrimaries: [],
            resolvedWakeUpChecks: []
        )

        let desired = desiredOccurrences(
            specs: specs,
            now: passNow,
            calendar: passCalendar,
            policy: policy,
            handled: handledProvider(),
            includeWakeUpChecks: includeWakeUpChecks
        )
        let plan = resyncPlan(desired: desired, scheduled: result.future)

        // What the store should hold: everything still live, minus what gets cancelled below.
        var entries = result.protected + result.future

        for entry in plan.toCancel {
            await engine.cancel(id: entry.alarmKitID)
            entries.removeAll { $0.alarmKitID == entry.alarmKitID }
            store.save(entries)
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
            } catch {
                lastIssue = .engine(String(describing: error))
            }
        }

        store.save(entries)
        authorization = engine.authorization
        lastResync = now()
    }

    // MARK: Helpers

    private func fetchAlarms() -> [WakeAlarm] {
        (try? modelContext.fetch(FetchDescriptor<WakeAlarm>())) ?? []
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

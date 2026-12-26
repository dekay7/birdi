import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData
import UIKit

/// The composition root: builds the container, the scheduling engine, the stores and the services that sit
/// on top of them, and wires the wake-history recorder into the scheduler (plan 01-11 left that call here).
///
/// Views reach it through the SwiftUI environment. Tests and previews build the same graph from injected
/// parts through `make(...)`.
@MainActor
@Observable
final class AppServices {
    let container: ModelContainer
    let settings: DeviceSettings
    let catalog: SoundCatalog
    let scheduler: AlarmScheduler
    let library: AlarmLibrary
    /// Held here because the scheduler's hooks capture the recorder strongly while the recorder only holds
    /// the library weakly. Without this reference the library would be released at once.
    let recorder: AlarmEventRecorder
    /// The AlarmKit IDs the AlarmKit Lab owns. The scheduler's `orphanExclusions` reads this same registry
    /// (same UserDefaults), so a resync never cancels a lab alarm as an orphan (plan 01-15 handoff).
    let labRegistry: LabRegistry
    /// The engine the scheduler uses, kept here so the AlarmKit Lab can schedule through the same one.
    let engine: any AlarmEngine
    /// Keeps the "Are you up?" notifications in step with the Wake-Up Check alarms and handles a tap on
    /// "I'm up". Built right after the services it needs, so it is set once inside `make` and never nil after.
    @ObservationIgnored private(set) var wakeUpChecks: WakeUpCheckCoordinator!
    /// Compares the stored time zone with the zone now and tells the user when a change moves an alarm to
    /// another day (SCHED-03). Set once inside `make`, like `wakeUpChecks`.
    @ObservationIgnored private(set) var timeZoneChanges: TimeZoneChangeCoordinator!
    /// Decides whether the full-screen "Are you up?" prompt is showing, from one rule over the stored Wake-Up
    /// Checks (CHK-02). Set once inside `make`, like `wakeUpChecks`.
    @ObservationIgnored private(set) var wakeUpPrompts: WakeUpPromptCoordinator!
    /// Starts and ends Bedside Mode and owns its one session (BED-01, BED-02). Set once inside `make`, like
    /// `wakeUpChecks`.
    @ObservationIgnored private(set) var bedside: BedsideCoordinator!
    /// Decides which Heavy Sleeper challenge screen shows. Set once inside `make`, like `wakeUpChecks`.
    @ObservationIgnored private(set) var challenges: ChallengeCoordinator!
    /// Set when Birdi could not open its saved alarms and is running from memory instead. Home shows it.
    let storageProblem: String?
    /// The state behind Settings, Diagnostics, Previews and tests. It needs nothing from the services above and
    /// touches none of them (T-01-50).
    let previewLab: DiagnosticsPreviewLab
    /// When each resync trigger last ran, for the Background refresh block of Previews and tests.
    let refreshLog: RefreshLog
    /// The camera, microphone, speech and motion seams of the challenges.
    let challengeEnvironment: ChallengeEnvironment

    private init(
        container: ModelContainer,
        settings: DeviceSettings,
        catalog: SoundCatalog,
        scheduler: AlarmScheduler,
        library: AlarmLibrary,
        recorder: AlarmEventRecorder,
        labRegistry: LabRegistry,
        engine: any AlarmEngine,
        storageProblem: String?,
        previewLab: DiagnosticsPreviewLab,
        refreshLog: RefreshLog,
        challengeEnvironment: ChallengeEnvironment
    ) {
        self.container = container
        self.settings = settings
        self.catalog = catalog
        self.scheduler = scheduler
        self.library = library
        self.recorder = recorder
        self.labRegistry = labRegistry
        self.engine = engine
        self.storageProblem = storageProblem
        self.previewLab = previewLab
        self.refreshLog = refreshLog
        self.challengeEnvironment = challengeEnvironment
    }

    /// The real app: on-disk SwiftData, AlarmKit, and this device's own settings.
    static func live() -> AppServices {
        make(
            engine: AlarmKitEngine(),
            inMemory: false,
            defaults: .standard,
            isPad: UIDevice.current.userInterfaceIdiom == .pad,
            wakeUpNotifier: UserNotificationsCheckNotifier(),
            timeZoneNotifier: UserNotificationsTimeZoneNotifier(),
            previewNotifier: UserNotificationsPreviewNotifier(),
            bedsideEnvironment: .live(),
            challengeEnvironment: .live(),
            challengeLaunch: .shared,
            backgroundRefreshStatus: { BackgroundRefreshAvailability(UIApplication.shared.backgroundRefreshStatus) }
        )
    }

    /// What the app builds when an XCTest bundle hosts it, so a test run never schedules a real alarm or
    /// touches the saved alarms of the simulator.
    static func forTestHost() -> AppServices {
        let suite = "birdi.testhost.\(UUID().uuidString)"
        return make(
            engine: FakeAlarmEngine(authorization: .notDetermined),
            inMemory: true,
            defaults: UserDefaults(suiteName: suite) ?? .standard,
            isPad: false
        )
    }

    /// Builds the whole graph from injected parts. `catalog` defaults to the bundled `sounds.json`, and
    /// `wakeUpNotifier`, `timeZoneNotifier` and `previewNotifier` to fakes, so a test never asks the system for
    /// anything.
    /// `backgroundRefreshStatus` reads the system's Background App Refresh setting; nil means `.unknown`.
    /// `makeContainer` builds the SwiftData container from the in-memory flag; nil means the real
    /// `BirdiModelContainer.make`. A test passes one that throws to play a store that will not open.
    static func make(
        engine: any AlarmEngine,
        inMemory: Bool,
        defaults: UserDefaults,
        isPad: Bool,
        catalog: SoundCatalog? = nil,
        wakeUpNotifier: (any WakeUpCheckNotifier)? = nil,
        timeZoneNotifier: (any TimeZoneNoticeNotifier)? = nil,
        previewNotifier: (any PreviewNotifier)? = nil,
        bedsideEnvironment: BedsideEnvironment? = nil,
        challengeEnvironment: ChallengeEnvironment? = nil,
        challengeLaunch: ChallengeLaunch? = nil,
        makeContainer: ((Bool) throws -> ModelContainer)? = nil,
        backgroundRefreshStatus: (@MainActor () -> BackgroundRefreshAvailability)? = nil,
        now: @escaping () -> Date = { Date() },
        calendar: @escaping () -> Calendar = { Calendar.autoupdatingCurrent }
    ) -> AppServices {
        let build: (Bool) throws -> ModelContainer = makeContainer ?? { try BirdiModelContainer.make(inMemory: $0) }
        var storageProblem: String?
        let container: ModelContainer
        do {
            container = try build(inMemory)
        } catch {
            // Keep the screens working from memory and tell the user on Home. The scheduler is told it may
            // not change the schedule (CR-01): an empty fallback would read as "no alarms" and cancel every
            // alarm AlarmKit holds, so alarms already scheduled keep ringing and nothing new is planned.
            storageProblem = error.localizedDescription
            do {
                container = try build(true)
            } catch {
                fatalError("Birdi could not create even an in-memory alarm store: \(error)")
            }
        }

        let resolvedCatalog = catalog ?? bundledCatalog()
        let settings = DeviceSettings(defaults: defaults, isPad: isPad)
        let context = container.mainContext
        let scheduler = AlarmScheduler(
            modelContext: context,
            engine: engine,
            store: ScheduledOccurrenceStore(defaults: defaults),
            settings: settings,
            catalog: resolvedCatalog,
            savedAlarmsAvailable: storageProblem == nil,
            now: now,
            calendar: calendar
        )
        let library = AlarmLibrary(modelContext: context, scheduler: scheduler)
        let recorder = AlarmEventRecorder(modelContext: context, now: now)
        recorder.install(on: scheduler, library: library)

        // The lab and the scheduler read one registry on one set of defaults. If they differed, the
        // scheduler would cancel the lab's alarms as orphans on the next resync.
        let labRegistry = LabRegistry(defaults: defaults)
        scheduler.orphanExclusions = { labRegistry.ids }

        let refreshLog = RefreshLog(defaults: defaults)
        let services = AppServices(
            container: container,
            settings: settings,
            catalog: resolvedCatalog,
            scheduler: scheduler,
            library: library,
            recorder: recorder,
            labRegistry: labRegistry,
            engine: engine,
            storageProblem: storageProblem,
            previewLab: DiagnosticsPreviewLab(
                notifier: previewNotifier ?? FakePreviewNotifier(),
                defaults: defaults,
                now: now,
                calendar: calendar,
                refreshLog: refreshLog,
                backgroundRefreshStatus: backgroundRefreshStatus ?? { BackgroundRefreshAvailability.unknown }
            ),
            refreshLog: refreshLog,
            challengeEnvironment: challengeEnvironment ?? ChallengeEnvironment()
        )

        // The coordinator needs the services it follows, so it is created after them. After every pass the
        // scheduler hands it the entries it saved (CHK-02).
        let coordinator = WakeUpCheckCoordinator(
            services: services,
            notifier: wakeUpNotifier ?? FakeWakeUpCheckNotifier(),
            defaults: defaults
        )
        services.wakeUpChecks = coordinator
        // The prompt follows the same entries: a pass that answers or removes a check closes the prompt, whoever
        // caused it. `evaluate` never waits on a pass, so it is safe to call from inside one.
        let prompts = WakeUpPromptCoordinator(services: services)
        services.wakeUpPrompts = prompts
        // Setting the store is what turns backup chains and challenge records on.
        let challengeStore = ChallengeSessionStore(defaults: defaults)
        scheduler.challengeSessions = challengeStore
        var bedsideSeams = bedsideEnvironment ?? .fake(screen: FakeScreen())
        let challenges = ChallengeCoordinator(
            services: services, store: challengeStore, environment: services.challengeEnvironment,
            display: bedsideSeams.screen, launch: challengeLaunch ?? ChallengeLaunch())
        services.challenges = challenges
        bedsideSeams.challengeNeedsScreen = { [weak challenges] in challenges?.needsScreen ?? false }
        scheduler.afterResync = { [weak coordinator, weak prompts, weak challenges] entries in
            await coordinator?.sync(entries: entries)
            challenges?.evaluate()
            prompts?.evaluate()
        }
        // Same defaults as the scheduler, so the stored zone and notice live beside the rest of the app's state.
        services.timeZoneChanges = TimeZoneChangeCoordinator(
            services: services,
            notifier: timeZoneNotifier ?? FakeTimeZoneNoticeNotifier(),
            defaults: defaults
        )
        // Nil means a fake screen, so the test host never dims or keeps awake the real one.
        let bedside = BedsideCoordinator(
            services: services,
            environment: bedsideSeams,
            defaults: defaults
        )
        services.bedside = bedside
        // Bedside Mode follows its own alarm ringing and stopping on the stream the scheduler already reads.
        // The recorder keeps `liveObserver`, so this is a second hook, not a second subscription (D-12).
        // The challenge first, so the Bedside side sees whether this ring belongs to one.
        scheduler.ringObserver = { [weak bedside, weak challenges] live in
            challenges?.handleLive(live)
            bedside?.handleLive(live)
        }
        return services
    }

    /// An AlarmKit Lab on this app's engine, registry and catalog (FND-07). Settings builds one when the
    /// Diagnostics screen opens.
    func makeAlarmKitLab() -> AlarmKitLab {
        let scheduler = self.scheduler
        return AlarmKitLab(
            engine: engine,
            registry: labRegistry,
            catalog: catalog,
            realScheduledCount: { scheduler.scheduledEntries().count }
        )
    }

    /// The tone list from the bundled `sounds.json`. A missing or unreadable manifest gives an empty catalog,
    /// so alarms still ring with the system sound instead of not being scheduled.
    static func bundledCatalog(bundle: Bundle = .main) -> SoundCatalog {
        guard
            let url = bundle.url(forResource: "sounds", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let catalog = try? SoundCatalog.decode(data)
        else {
            return .empty
        }
        return catalog
    }
}

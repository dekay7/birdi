import BackgroundTasks
import Foundation
import Observation
import OSLog
import SwiftUI

/// Every trigger that makes Birdi resync its alarms besides the ones the library fires on an edit
/// (SCHED-03, SCHED-04): a time zone change, a new calendar day, the app returning to the foreground, and
/// the daily background refresh. Each one, and the launch, first asks the time zone coordinator whether the
/// zone moved since it last looked, so the user is told when a change moves an alarm to another day.
///
/// All of them funnel into `AlarmScheduler.resyncAll`, which is single-flight, so a burst of triggers
/// (a time zone change right as the app foregrounds) costs one pass plus at most one follow-up.
@MainActor
@Observable
final class AppLifecycle {
    /// Sends the refresh request to the system. Tests replace it, because the simulator rejects requests.
    typealias RefreshSubmitter = @MainActor (BGAppRefreshTaskRequest) throws -> Void

    /// How far ahead the next background refresh is requested. iOS decides when, and whether, it runs.
    static let refreshInterval: TimeInterval = 12 * 60 * 60

    /// `<bundle id>.refresh`, which matches `$(PRODUCT_BUNDLE_IDENTIFIER).refresh` in project.yml's
    /// `BGTaskSchedulerPermittedIdentifiers`.
    static var refreshTaskIdentifier: String {
        (Bundle.main.bundleIdentifier ?? "Birdi") + ".refresh"
    }

    /// The reason of the most recent trigger, set before its resync starts.
    private(set) var lastResyncReason: ResyncReason?

    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let notificationCenter: NotificationCenter
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let submitRefresh: RefreshSubmitter
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Birdi",
        category: "lifecycle"
    )
    /// The resync the latest trigger started. Tests await it.
    @ObservationIgnored private(set) var lastResyncTask: Task<Void, Never>?

    init(
        services: AppServices,
        notificationCenter: NotificationCenter = .default,
        now: @escaping () -> Date = { Date() },
        submitRefresh: @escaping RefreshSubmitter = { try BGTaskScheduler.shared.submit($0) }
    ) {
        self.services = services
        self.notificationCenter = notificationCenter
        self.now = now
        self.submitRefresh = submitRefresh
    }

    /// Starts listening for time zone and day changes. Calling it again does nothing.
    func start() {
        guard observers.isEmpty else { return }
        let triggers: [(Notification.Name, ResyncReason)] = [
            (.NSSystemTimeZoneDidChange, .timeZoneChange),
            (.NSCalendarDayChanged, .dayChange),
        ]
        for (name, reason) in triggers {
            let token = notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.resync(reason) }
            }
            observers.append(token)
        }
        // A cold launch compares the stored time zone before the first pass, so a change that happened while
        // Birdi was closed is found now and not only when the next event arrives (SCHED-03).
        services.timeZoneChanges?.checkForChange()
    }

    func stop() {
        for token in observers { notificationCenter.removeObserver(token) }
        observers.removeAll()
    }

    /// Foreground resyncs, and the next background refresh when the app leaves the screen.
    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            resync(.foreground)
        case .background:
            scheduleNextRefresh()
        default:
            break
        }
    }

    /// Submits the next refresh request, about 12 hours out. The time, the earliest start and the answer are kept
    /// in the refresh log for Previews and tests. A refused request is logged and ignored: the
    /// simulator always refuses, and the launch and foreground resyncs still keep the schedule current.
    func scheduleNextRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskIdentifier)
        request.earliestBeginDate = now().addingTimeInterval(Self.refreshInterval)
        let asked = now()
        do {
            try submitRefresh(request)
            services.refreshLog.recordRequest(asked: asked, earliestStart: request.earliestBeginDate, outcome: .accepted)
        } catch {
            services.refreshLog.recordRequest(
                asked: asked, earliestStart: request.earliestBeginDate, outcome: .refused(by: error))
            logger.error("Could not submit the background refresh: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// What the background refresh handler runs. The next request goes in first, so the chain of daily
    /// refreshes survives even when this run is cut short by the system.
    func runBackgroundRefresh() async {
        // The record goes in first of all, so "Birdi's refresh last ran" is true even when the rest is cut short.
        services.refreshLog.record(.backgroundRefresh, at: now())
        scheduleNextRefresh()
        await resync(.backgroundRefresh).value
    }

    /// Records the reason, then resyncs in the background of the caller.
    @discardableResult
    func resync(_ reason: ResyncReason) -> Task<Void, Never> {
        lastResyncReason = reason
        services.refreshLog.record(reason, at: now())
        // Synchronous and before the pass below, so the stored zone is updated before a second trigger can
        // run. The notification it may start is its own task, and nothing here waits for it (T-01-37).
        services.timeZoneChanges?.checkForChange()
        let scheduler = services.scheduler
        let wakeUpChecks = services.wakeUpChecks
        let task = Task { @MainActor in
            // Wake-Up Checks are planned only while notifications are allowed, and the user can change that
            // in iOS Settings at any time, so every pass the lifecycle starts reads the answer first (D-08).
            // A background refresh can start a fresh process, where nothing has read it yet.
            await wakeUpChecks?.refreshAuthorization()
            await scheduler.resyncAll(reason: reason)
        }
        lastResyncTask = task
        return task
    }
}

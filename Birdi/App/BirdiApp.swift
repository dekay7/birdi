import SwiftUI

@main
struct BirdiApp: App {
    /// The delegate owns the services graph, so one graph serves the whole process and the notification
    /// delegate it registers at launch talks to the same scheduler the views use (CHK-02).
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        // Local copies, so the Sendable closures below capture the services and not the whole App value.
        let services = appDelegate.services
        let lifecycle = appDelegate.lifecycle
        return WindowGroup {
            NavigationStack {
                AlarmsHomeView()
            }
            // One "Are you up?" cover above both Home sheets (CHK-02).
            .wakeUpPromptCover(services.wakeUpPrompts)
            // The Bedside Mode screen, one cover at the root like the prompt above (BED-01).
            .bedsideCover(services.bedside)
            .environment(services)
            .modelContainer(services.container)
            .task {
                // SCHED-03: listen for time zone and day changes, follow AlarmKit, then bring the schedule
                // in line with the data.
                lifecycle.start()
                // D-08: whether Wake-Up Checks are planned depends on the notification permission, so read
                // it before the first pass.
                await services.wakeUpChecks.refreshAuthorization()
                services.scheduler.startObserving()
                await services.scheduler.resyncAll(reason: .launch)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            lifecycle.handleScenePhase(phase)
        }
        // SCHED-04: iOS runs this about once a day when it chooses to. The handler tops the window up and
        // asks for the next run.
        .backgroundTask(.appRefresh(AppLifecycle.refreshTaskIdentifier)) {
            await lifecycle.runBackgroundRefresh()
        }
    }
}

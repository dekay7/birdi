import SwiftUI

@main
struct BirdiApp: App {
    @State private var services: AppServices
    @State private var lifecycle: AppLifecycle
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let isTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let services = isTestHost ? AppServices.forTestHost() : AppServices.live()
        _services = State(initialValue: services)
        _lifecycle = State(initialValue: AppLifecycle(services: services))
    }

    var body: some Scene {
        // Local copies, so the Sendable closures below capture the services and not the whole App value.
        let services = self.services
        let lifecycle = self.lifecycle
        return WindowGroup {
            NavigationStack {
                AlarmsHomeView()
            }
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

import SwiftUI

@main
struct BirdiApp: App {
    @State private var services: AppServices

    init() {
        let isTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        _services = State(initialValue: isTestHost ? AppServices.forTestHost() : AppServices.live())
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                AlarmsHomeView()
            }
            .environment(services)
            .modelContainer(services.container)
            .task {
                // SCHED-03: follow AlarmKit from here on, then bring the schedule in line with the data.
                services.scheduler.startObserving()
                await services.scheduler.resyncAll(reason: .launch)
            }
        }
    }
}

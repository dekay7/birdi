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
            // The Active Alarm is not a cover: it has a window of its own above the sheets, covers and alerts
            // shown from here, so a ring is never hidden behind one of them (ACT-04, G-02-20).
            .activeAlarmWindow(services.bedside)
            // The alert button can arrive while Birdi is already on screen (HS-13).
            .onChange(of: ChallengeLaunch.shared.requestCount) { services.challenges.evaluate() }
            .environment(services)
            .modelContainer(services.container)
            .task {
                // SCHED-03: listen for time zone and day changes, follow AlarmKit, then bring the schedule
                // in line with the data.
                lifecycle.start()
                // D-08: a Bedside Mode that was killed left the screen dark. Give the brightness back before
                // anything else, so the first screen the user sees is readable.
                services.bedside.recoverIfNeeded()
                // An unfinished challenge is up before the first await, so Home does not flash (HS-14). The
                // first scene phase is not reported as a change, so an active launch is passed on here.
                services.challenges.evaluate(opening: true)
                if UIApplication.shared.applicationState == .active {
                    services.challenges.handleScenePhase(.active)
                }
                // D-08: whether Wake-Up Checks are planned depends on the notification permission, so read
                // it before the first pass.
                await services.wakeUpChecks.refreshAuthorization()
                services.scheduler.startObserving()
                await services.scheduler.resyncAll(reason: .launch)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            lifecycle.handleScenePhase(phase)
            services.challenges.handleScenePhase(phase)
            // The background suspends Bedside Mode and gives the screen back (D-25). An inactive scene (a call banner, Control Center) leaves it running and gives back only
            // the brightness until the scene is active again (D-23).
            services.bedside.handleScenePhase(phase)
        }
        // SCHED-04: iOS runs this about once a day when it chooses to. The handler tops the window up and
        // asks for the next run.
        .backgroundTask(.appRefresh(AppLifecycle.refreshTaskIdentifier)) {
            await lifecycle.runBackgroundRefresh()
        }
    }
}

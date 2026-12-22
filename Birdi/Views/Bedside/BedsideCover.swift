import SwiftUI

/// Presents Bedside Mode and the Active Alarm as one full-screen cover over the app root, in the shape of
/// `WakeUpPromptCover`.
///
/// The cover follows `coordinator.route`. Bedside Mode and the Active Alarm are two routes of the same cover:
/// the cover's own identity never changes, so a new route swaps the content in place (a 0.3 second crossfade)
/// and never stacks a second cover or leaves a blank gap between the sunrise and the Active Alarm. If the
/// system ever dismisses the cover (the binding's setter gets nil), that counts as a swipe-up exit, so the
/// saved brightness and auto-lock always come back.
private struct BedsideCover: ViewModifier {
    let coordinator: BedsideCoordinator

    /// The one identity of the cover, whatever route it shows.
    private struct CoverItem: Identifiable {
        let id = "bedside-cover"
    }

    func body(content: Content) -> some View {
        content.fullScreenCover(
            item: Binding<CoverItem?>(
                get: { coordinator.route == nil ? nil : CoverItem() },
                set: { newValue in
                    if newValue == nil {
                        coordinator.coverDismissed()
                    }
                }
            )
        ) { _ in
            ZStack {
                switch coordinator.route {
                case .bedside:
                    if let session = coordinator.session {
                        BedsideView(session: session, onExit: { coordinator.exitBedside(.swipeUp) })
                            .transition(.opacity)
                    }
                case .activeAlarm(let info):
                    ActiveAlarmView(
                        label: info.label,
                        fireDate: info.fireDate,
                        onSlideToWake: { Task { await coordinator.slideToWake() } }
                    )
                    .transition(.opacity)
                case nil:
                    EmptyView()
                }
            }
            .animation(.easeInOut(duration: 0.3), value: coordinator.route?.id)
        }
    }
}

extension View {
    /// The Bedside Mode cover above everything under this view.
    func bedsideCover(_ coordinator: BedsideCoordinator) -> some View {
        modifier(BedsideCover(coordinator: coordinator))
    }
}

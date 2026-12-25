import SwiftUI

/// Presents Bedside Mode as a full-screen cover over the app root, in the shape of `WakeUpPromptCover`.
///
/// The cover follows `coordinator.session` alone and only ever shows the Bedside screen. The Active Alarm has
/// its own window above this cover (`ActiveAlarmWindow`), so at the ring Bedside Mode stays underneath, and
/// both surfaces end in the same color, so there is no jump (D-10). If the system ever dismisses the cover (the
/// binding's setter gets nil), that counts as a swipe-up exit, so the saved brightness and auto-lock always
/// come back.
private struct BedsideCover: ViewModifier {
    let coordinator: BedsideCoordinator

    /// The one identity of the cover.
    private struct CoverItem: Identifiable {
        let id = "bedside-cover"
    }

    func body(content: Content) -> some View {
        content.fullScreenCover(
            item: Binding<CoverItem?>(
                get: { coordinator.session == nil ? nil : CoverItem() },
                set: { newValue in
                    if newValue == nil {
                        coordinator.coverDismissed()
                    }
                }
            )
        ) { _ in
            if let session = coordinator.session {
                BedsideView(session: session, onExit: { coordinator.exitBedside(.swipeUp) })
            }
        }
    }
}

extension View {
    /// The Bedside Mode cover above everything under this view.
    func bedsideCover(_ coordinator: BedsideCoordinator) -> some View {
        modifier(BedsideCover(coordinator: coordinator))
    }
}

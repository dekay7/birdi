import SwiftUI

/// Presents Bedside Mode as one full-screen cover over the app root, in the shape of `WakeUpPromptCover`.
///
/// The cover follows `coordinator.route`. If the system ever dismisses it (the binding's setter gets nil), that
/// counts as a swipe-up exit, so the saved brightness and auto-lock always come back.
private struct BedsideCover: ViewModifier {
    let coordinator: BedsideCoordinator

    func body(content: Content) -> some View {
        content.fullScreenCover(
            item: Binding<BedsideRoute?>(
                get: { coordinator.route },
                set: { newValue in
                    if newValue == nil {
                        coordinator.exitBedside(.swipeUp)
                    }
                }
            )
        ) { route in
            switch route {
            case .bedside:
                if let session = coordinator.session {
                    BedsideView(session: session, onExit: { coordinator.exitBedside(.swipeUp) })
                }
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

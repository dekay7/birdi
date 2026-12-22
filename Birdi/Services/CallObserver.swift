import CallKit

// The seam between Bedside Mode and the phone's calls (D-24). Bedside Mode only ever talks to a `CallObserving`,
// so what a call does to it runs in CI against `FakeCalls` without a device. CallKit is imported only here.
// Apple does not allow CallKit in apps on the mainland China App Store.

/// Whether a call is active, and nothing else about it.
@MainActor
protocol CallObserving: AnyObject {
    var hasActiveCall: Bool { get }
}

/// The real calls. A call that has not ended counts, so a ringing, dialing, connected or held one does, and so
/// do FaceTime and other calling apps that report to the system. It sets no delegate and keeps no call detail.
@MainActor
final class SystemCallObserver: CallObserving {
    private let observer = CXCallObserver()

    var hasActiveCall: Bool {
        observer.calls.contains { !$0.hasEnded }
    }
}

/// Settable calls used by tests and previews. There is no call until a test says so.
@MainActor
final class FakeCalls: CallObserving {
    var hasActiveCall: Bool

    nonisolated init(hasActiveCall: Bool = false) {
        self.hasActiveCall = hasActiveCall
    }
}

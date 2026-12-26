import SwiftUI

@MainActor
@Observable
final class HoldTimer {
    private(set) var secondsLeft: Int?

    @ObservationIgnored private let sleep: WakeUpPromptCoordinator.Sleeper

    init(sleep: @escaping WakeUpPromptCoordinator.Sleeper) {
        self.sleep = sleep
    }

    func start(onComplete: @escaping () -> Void) {}

    func cancel() {}
}

import BirdiCore
import SwiftUI
import UIKit

/// The 5 seconds of the escape hatch (HS-08), counted in whole seconds. Like the peek of Bedside Mode, a
/// generation counter makes a late wake-up of a cancelled wait do nothing (T-03-25).
@MainActor
@Observable
final class HoldTimer {
    static let seconds = 5

    /// What the countdown shows, or nil when nothing is held.
    private(set) var secondsLeft: Int?

    @ObservationIgnored private let sleep: WakeUpPromptCoordinator.Sleeper
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var completion: (() -> Void)?

    init(sleep: @escaping WakeUpPromptCoordinator.Sleeper) {
        self.sleep = sleep
    }

    /// Starts from 5. `onComplete` is called once, unless `cancel()` or another start comes first.
    func start(onComplete: @escaping () -> Void) {
        generation += 1
        let mine = generation
        secondsLeft = Self.seconds
        completion = onComplete
        let sleep = sleep
        Task { [weak self] in
            while true {
                await sleep(1)
                guard let self, mine == generation, let left = secondsLeft else { return }
                if left > 1 {
                    secondsLeft = left - 1
                } else {
                    secondsLeft = nil
                    completion?()
                    return
                }
            }
        }
    }

    func cancel() {
        generation += 1
        secondsLeft = nil
        completion = nil
    }
}

/// "Can't complete challenge?": held for 5 seconds it switches to Tap. Letting go, sliding off by more than
/// 40 points or leaving Birdi empties it. For VoiceOver and Switch Control it is one button that starts the same
/// 5 seconds without holding, and cancels them when activated again.
struct EscapeHatch: View {
    let secondLine: String
    let onComplete: () -> Void

    @State private var hold: HoldTimer
    /// The finger left the control or the hold is over, so nothing starts again until it lifts.
    @State private var isSpent = false
    @GestureState private var isTouching = false

    static let slack: CGFloat = 40

    init(secondLine: String, sleep: @escaping WakeUpPromptCoordinator.Sleeper, onComplete: @escaping () -> Void) {
        self.secondLine = secondLine
        self.onComplete = onComplete
        _hold = State(initialValue: HoldTimer(sleep: sleep))
    }

    private var isHeld: Bool { hold.secondsLeft != nil }

    var body: some View {
        VStack(spacing: 0) {
            Text(ChallengeText.escapeHatchTitle)
                .font(.body.weight(.semibold))
            Text(hold.secondsLeft.map(ChallengeText.holdingLine) ?? secondLine)
                .font(.body)
                .monospacedDigit()
        }
        .foregroundStyle(ActiveAlarmView.ink)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 64)
        .background {
            ZStack {
                ActiveAlarmView.ink.opacity(0.12)
                ActiveAlarmView.ink.opacity(0.3)
                    .scaleEffect(x: isHeld ? 1 : 0, anchor: .leading)
                    .animation(
                        isHeld ? .linear(duration: Double(HoldTimer.seconds)) : .easeOut(duration: 0.2),
                        value: isHeld)
            }
            .clipShape(Capsule())
        }
        .contentShape(Capsule())
        .overlay {
            GeometryReader { proxy in
                Color.clear
                    .contentShape(Capsule())
                    .gesture(press(in: proxy.size))
            }
        }
        .onChange(of: isTouching) {
            // Also when the system takes the touch away, which ends no gesture.
            if !isTouching {
                isSpent = false
                hold.cancel()
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: hold.secondsLeft) { _, new in new != nil }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            hold.cancel()
        }
        .onDisappear { hold.cancel() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ChallengeText.escapeHatchTitle)
        .accessibilityValue(hold.secondsLeft.map(ChallengeText.holdingLine) ?? secondLine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            if isHeld {
                hold.cancel()
            } else {
                AccessibilityNotification.Announcement(ChallengeText.escapeHatchAnnouncement).post()
                hold.start(onComplete: onComplete)
            }
        }
    }

    private func press(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                let area = CGRect(origin: .zero, size: size).insetBy(dx: -Self.slack, dy: -Self.slack)
                guard area.contains(value.location) else {
                    isSpent = true
                    hold.cancel()
                    return
                }
                guard !isSpent, !isHeld else { return }
                isSpent = true
                hold.start(onComplete: onComplete)
            }
            .onEnded { _ in
                isSpent = false
                hold.cancel()
            }
    }
}

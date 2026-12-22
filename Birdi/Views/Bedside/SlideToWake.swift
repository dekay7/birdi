import BirdiCore
import SwiftUI

/// The control that stops a ringing alarm (D-11, UI-SPEC section 5). A 64 point capsule track holds a 56 point
/// knob; dragging the knob to 85 percent of its travel completes it. Only a horizontal drag moves the knob,
/// and a short or mostly vertical drag springs back and stops nothing (T-02-19).
///
/// The control only reports completion. What stopping means (the AlarmKit stop, the screen coming back) is the
/// caller's.
struct SlideToWake: View {
    let onComplete: () -> Void

    /// The height of the track, in points (UI-SPEC, fixed control size).
    static let trackHeight: CGFloat = 64
    /// The size of the knob, in points.
    static let knobSize: CGFloat = 56
    /// The gap between the knob and the track's edge, in points.
    static let inset: CGFloat = 4

    /// How far along its travel the knob is, from 0 to 1.
    @State private var progress: Double = 0
    /// True once it completed, so a second drag or a second action cannot report twice.
    @State private var isComplete = false
    /// Counts completions so the success haptic fires exactly once per completion.
    @State private var completions = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let trackWidth = proxy.size.width
            let travel = max(trackWidth - Self.knobSize - 2 * Self.inset, 0)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(ActiveAlarmView.ink.opacity(0.12))

                Text(ActiveAlarmText.slideTitle)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ActiveAlarmView.ink.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .opacity(1 - progress)

                Circle()
                    .fill(ActiveAlarmView.knobColor)
                    .frame(width: Self.knobSize, height: Self.knobSize)
                    .overlay {
                        Image(systemName: "arrow.right")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    .padding(Self.inset)
                    .offset(x: progress * travel)
                    .gesture(drag(trackWidth: trackWidth))
            }
        }
        .frame(height: Self.trackHeight)
        .sensoryFeedback(.success, trigger: completions)
        // One button for VoiceOver and Switch Control: the drag cannot be done with those, so a double tap
        // completes it (UI-SPEC accessibility). It is the same completion the drag reaches.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ActiveAlarmText.slideTitle)
        .accessibilityHint("Stops the alarm.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { complete() }
    }

    private func drag(trackWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard !isComplete else { return }
                progress = SlideToWakeMath.progress(
                    translation: Double(value.translation.width),
                    trackWidth: Double(trackWidth),
                    knobWidth: Double(Self.knobSize + 2 * Self.inset)
                )
            }
            .onEnded { value in
                guard !isComplete else { return }
                let reached = SlideToWakeMath.progress(
                    translation: Double(value.translation.width),
                    trackWidth: Double(trackWidth),
                    knobWidth: Double(Self.knobSize + 2 * Self.inset)
                )
                // A drag that went more up or down than sideways is not a slide, however far it reached.
                let isHorizontal = abs(value.translation.width) >= abs(value.translation.height)
                if isHorizontal, SlideToWakeMath.isComplete(reached) {
                    complete()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3)) { progress = 0 }
                }
            }
    }

    /// Snaps the knob to the end over 0.2 seconds, plays the success haptic and reports once.
    private func complete() {
        guard !isComplete else { return }
        isComplete = true
        withAnimation(.easeOut(duration: 0.2)) { progress = 1 }
        completions += 1
        onComplete()
    }
}

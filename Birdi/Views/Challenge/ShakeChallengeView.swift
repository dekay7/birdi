import SwiftUI

/// The Shake challenge (HS-03). Counting starts when the screen appears, so there is no button. The symbol tilts
/// on each counted shake, and stays still with Reduce Motion.
struct ShakeChallengeView: View {
    let count: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tilt = 0.0

    var body: some View {
        Image(systemName: "iphone.radiowaves.left.and.right")
            .font(.system(size: 96))
            .foregroundStyle(ActiveAlarmView.ink)
            .rotationEffect(.degrees(tilt))
            .accessibilityHidden(true)
            .onChange(of: count) {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.08)) {
                    tilt = count.isMultiple(of: 2) ? 12 : -12
                } completion: {
                    withAnimation(.easeOut(duration: 0.12)) { tilt = 0 }
                }
            }
    }
}

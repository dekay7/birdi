import BirdiCore
import SwiftUI

/// The Tap challenge (HS-04): one large button. Each finished tap is one attempt.
struct TapChallengeView: View {
    let windowHeight: CGFloat
    let onTap: () -> Void

    /// 200 points, or 160 in a short window.
    static func diameter(windowHeight: CGFloat) -> CGFloat {
        windowHeight < 700 ? 160 : 200
    }

    static func position(count: Int, seed: UInt64, field: CGSize) -> TapPosition {
        TapPosition(x: 0, y: 0)
    }

    var body: some View {
        let diameter = Self.diameter(windowHeight: windowHeight)
        TapButton(diameter: diameter, action: onTap)
    }
}

/// The orange circle labelled "Tap".
struct TapButton: View {
    let diameter: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(ChallengeText.tapButtonLabel)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: diameter, height: diameter)
                .background(ActiveAlarmView.knobColor, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(TapButtonStyle())
    }
}

/// Shrinks a little while pressed, or dims with Reduce Motion.
private struct TapButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.8 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

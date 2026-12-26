import BirdiCore
import SwiftUI

/// The Tap challenge (HS-04): one large button. Each finished tap is one attempt. A moving button (D-12) is at a
/// new spot after each one, and a tap beside it counts nothing.
struct TapChallengeView: View {
    let windowHeight: CGFloat
    /// Set for a moving button: with the count it says where the button is.
    var movingSeed: UInt64? = nil
    var count = 0
    let onTap: () -> Void

    /// 200 points, or 160 in a short window.
    static func diameter(windowHeight: CGFloat) -> CGFloat {
        windowHeight < 700 ? 160 : 200
    }

    /// Where the moving button is after `count` taps. It follows from the stored record alone, so it is the same
    /// after a relaunch.
    static func position(count: Int, seed: UInt64, field: CGSize) -> TapPosition {
        var position = TapChallenge.next(
            after: nil, index: 0, seed: seed, fieldWidth: field.width, fieldHeight: field.height)
        for index in stride(from: 1, through: count, by: 1) {
            position = TapChallenge.next(
                after: position, index: index, seed: seed, fieldWidth: field.width, fieldHeight: field.height)
        }
        return position
    }

    var body: some View {
        if let movingSeed {
            MovingTapField(seed: movingSeed, count: count, onTap: onTap)
        } else {
            TapButton(diameter: Self.diameter(windowHeight: windowHeight), action: onTap)
        }
    }
}

/// The free area the small button jumps around in. The button fades out and in again at the new spot and keeps
/// its identity, so VoiceOver stays on it.
private struct MovingTapField: View {
    let seed: UInt64
    let count: Int
    let onTap: () -> Void

    /// The count the button is placed for. It follows `count` once the button has faded out.
    @State private var placed: Int?
    @State private var opacity = 1.0

    var body: some View {
        GeometryReader { proxy in
            let position = TapChallengeView.position(count: placed ?? count, seed: seed, field: proxy.size)
            let center = TapChallenge.center(
                position, fieldWidth: proxy.size.width, fieldHeight: proxy.size.height)
            TapButton(diameter: TapChallenge.movingDiameter, action: onTap)
                .opacity(opacity)
                .position(x: center.x, y: center.y)
        }
        .frame(minHeight: 240)
        .onAppear { placed = count }
        .onChange(of: count) { _, next in
            withAnimation(.easeOut(duration: 0.1)) {
                opacity = 0
            } completion: {
                placed = next
                withAnimation(.easeOut(duration: 0.1)) { opacity = 1 }
            }
        }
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

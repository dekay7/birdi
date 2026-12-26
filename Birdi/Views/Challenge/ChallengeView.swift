import BirdiCore
import SwiftUI

/// The layout every challenge shares (03-UI-SPEC section 5). It takes plain values and closures, so Previews and
/// tests can show it without a challenge. It makes no sound (D-02).
struct ChallengeFrame<Area: View, Hatch: View>: View {
    let alarmLine: String
    let instruction: String
    /// Why the challenge changed, or nil.
    var message: String?
    let type: ChallengeType
    let count: Int
    let target: Int
    let status: String
    /// The challenge's own controls. It gets the height of the window and takes the free space.
    @ViewBuilder let area: (CGFloat) -> Area
    @ViewBuilder let hatch: () -> Hatch

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var focus: Focus?

    private enum Focus { case instruction, message }

    private var ink: Color { ActiveAlarmView.ink }

    var body: some View {
        ZStack {
            ActiveAlarmView.background.ignoresSafeArea()

            GeometryReader { proxy in
                let windowHeight = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
                ScrollView {
                    VStack(spacing: 0) {
                        header
                        counter
                        area(windowHeight)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(.top, 24)
                        hatch()
                            .padding(.top, 24)
                            .padding(.bottom, 24)
                    }
                    .padding(.horizontal, 24)
                    .frame(maxWidth: ActiveAlarmView.maxContentWidth)
                    .frame(minHeight: proxy.size.height)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
        .onAppear { focus = .instruction }
        .onChange(of: message) {
            if message != nil { focus = .message }
        }
        .onChange(of: count) {
            if count > 0, count % 10 == 0, type == .shake || type == .tap {
                announce(ChallengeText.accessibilityCounter(count, of: target, type: type))
            } else if type == .mantra, count > 0 {
                announce(ChallengeText.accessibilityCounter(count, of: target, type: type))
            }
        }
        .onChange(of: status) { announce(status) }
    }

    @ViewBuilder
    private var header: some View {
        Text(alarmLine)
            .font(.subheadline)
            .foregroundStyle(ink.opacity(0.7))
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.top, 24)

        Text(instruction)
            .font(.title2.weight(.semibold))
            .foregroundStyle(ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($focus, equals: .instruction)
            .padding(.top, 8)

        if let message {
            ChallengeMessageCard(message: message)
                .accessibilityFocused($focus, equals: .message)
                .padding(.top, 16)
        }
    }

    @ViewBuilder
    private var counter: some View {
        Group {
            if type == .photoHunt {
                Text(ChallengeText.photoCounter(found: count))
                    .font(.title2.weight(.semibold))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(count)")
                        .font(.system(size: 96, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text(ChallengeText.counterSuffix(target: target))
                        .font(.title2.weight(.semibold))
                }
            }
        }
        .foregroundStyle(ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ChallengeText.accessibilityCounter(count, of: target, type: type))
        .padding(.top, 16)

        // One step needs no bar.
        if type != .photoHunt {
            ProgressBar(fraction: target > 0 ? Double(count) / Double(target) : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: count)
                .accessibilityHidden(true)
                .padding(.top, 16)
        }

        Text(status)
            .font(.body)
            .foregroundStyle(ink)
            .multilineTextAlignment(.center)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 48)
            .padding(.top, 16)
    }

    private func announce(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}

private struct ProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(ActiveAlarmView.ink.opacity(0.12))
                Capsule()
                    .fill(ActiveAlarmView.knobColor)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 8)
    }
}

/// The card that says why the challenge is not the one the alarm asked for.
struct ChallengeMessageCard: View {
    let message: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "info.circle")
                .accessibilityHidden(true)
            Text(message)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.body)
        .foregroundStyle(ActiveAlarmView.ink)
        .padding(16)
        .background(ActiveAlarmView.ink.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }
}

/// The primary button of the ringing and challenge screens: full width, 64 points, sunrise orange.
struct ChallengePrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(ActiveAlarmView.knobColor, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

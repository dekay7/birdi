import BirdiCore
import SwiftUI

/// The done and the 30 minute end screen (03-UI-SPEC section 12).
struct ChallengeEndView: View {
    /// `.done` or `.ended`.
    let screen: ChallengeScreen
    let sleep: WakeUpPromptCoordinator.Sleeper
    let onClose: () -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    /// The done screen closes by itself, unless VoiceOver is reading it. The end screen stays.
    static func closesItself(_ screen: ChallengeScreen, voiceOver: Bool) -> Bool {
        if case .done = screen { return !voiceOver }
        return false
    }

    var body: some View {
        ZStack {
            ActiveAlarmView.background.ignoresSafeArea()

            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 16) {
                        Spacer(minLength: 24)
                        Image(systemName: symbol)
                            .font(.system(size: 96))
                            .accessibilityHidden(true)
                        Text(title)
                            .font(.title2.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text(message)
                            .font(.body)
                            .lineSpacing(4)
                        Spacer(minLength: 24)
                        ChallengePrimaryButton(title: ChallengeText.closeTitle, action: onClose)
                            .padding(.bottom, 48)
                    }
                    .foregroundStyle(ActiveAlarmView.ink)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .frame(maxWidth: ActiveAlarmView.maxContentWidth)
                    .frame(minHeight: proxy.size.height)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
        .task {
            guard Self.closesItself(screen, voiceOver: voiceOver) else { return }
            await sleep(3)
            guard !Task.isCancelled else { return }
            onClose()
        }
    }

    private var symbol: String {
        if case .done = screen { return "checkmark.circle.fill" }
        return "alarm"
    }

    private var title: String {
        if case .done = screen { return ChallengeText.completionTitle }
        return ChallengeText.endTitle
    }

    private var message: String {
        switch screen {
        case .done(let result):
            if let time = result.earlyAlarmTime {
                ChallengeText.earlyCompletionBody(time: time, calendar: calendar, locale: locale)
            } else {
                result.hasCheckAhead ? ChallengeText.completionBodyCheckAhead : ChallengeText.completionBody
            }
        case .ended(let hasOtherAlarm):
            ChallengeText.endMessage(hasOtherAlarm: hasOtherAlarm)
        case .challenge:
            ""
        }
    }
}

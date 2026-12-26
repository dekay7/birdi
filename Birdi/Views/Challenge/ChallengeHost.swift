import BirdiCore
import SwiftUI

/// Turns the coordinator's state into the plain challenge views.
struct ChallengeHost: View {
    let coordinator: ChallengeCoordinator
    let environment: ChallengeEnvironment

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    var body: some View {
        if case .challenge(let session)? = coordinator.screen {
            // Keyed on the occurrence: a new backup keeps the view and its state.
            challenge(session).id(session.ref)
        } else {
            ActiveAlarmView.background.ignoresSafeArea()
        }
    }

    private func challenge(_ session: ChallengeSession) -> some View {
        ChallengeFrame(
            alarmLine: ChallengeText.alarmLine(
                label: session.label, time: session.alarmTime, calendar: calendar, locale: locale),
            instruction: Self.instruction(for: session),
            message: Self.message(for: session),
            type: session.type,
            count: session.progress,
            target: session.target,
            status: Self.status(for: session, isRinging: coordinator.isRinging),
            area: { height in area(session, windowHeight: height) },
            hatch: { EmptyView() }
        )
        .sensoryFeedback(.impact(weight: .light), trigger: session.progress)
    }

    @ViewBuilder
    private func area(_ session: ChallengeSession, windowHeight: CGFloat) -> some View {
        switch session.type {
        case .tap:
            TapChallengeView(windowHeight: windowHeight, onTap: { coordinator.attempt() })
        case .shake, .mantra, .photoHunt:
            Color.clear
        }
    }

    static func instruction(for session: ChallengeSession) -> String {
        switch session.type {
        case .shake: ChallengeText.shakeInstruction
        case .tap: ChallengeText.tapInstruction
        case .mantra: ChallengeText.mantraInstruction
        case .photoHunt:
            PhotoObjectCatalog.object(id: session.photoObjectID).map(ChallengeText.findInstruction)
                ?? ChallengeText.photoHuntTypeName
        }
    }

    static func message(for session: ChallengeSession) -> String? {
        guard let reason = session.switchReason else { return nil }
        // The hatch on a moving Tap only stops the button.
        if reason == .escapeHatch, session.config.challengeType == .tap {
            return ChallengeText.buttonStaysStillMessage
        }
        return ChallengeText.message(for: reason, target: session.target)
    }

    static func status(for session: ChallengeSession, isRinging: Bool) -> String {
        if isRinging {
            switch session.type {
            case .shake, .tap: return ChallengeText.statusRingingMotion
            case .mantra: return ChallengeText.statusRingingMantra
            case .photoHunt:
                return session.config.usePrivacyPhotoPicker
                    ? ChallengeText.statusRingingPicker : ChallengeText.statusRingingPhoto
            }
        }
        return session.progress == 0 ? ChallengeText.statusBeforeFirstAttempt : ChallengeText.statusKeepGoing
    }
}

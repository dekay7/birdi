import BirdiCore
import SwiftUI
import UIKit

/// Turns the coordinator's state into the plain challenge views.
struct ChallengeHost: View {
    let coordinator: ChallengeCoordinator
    let environment: ChallengeEnvironment

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @State private var shakes = ShakeRunner()

    var body: some View {
        content
            .onAppear { syncShakes() }
            .onChange(of: isShake) { syncShakes() }
            .onChange(of: coordinator.isSceneActive) { syncShakes() }
            .onDisappear { shakes.end() }
    }

    private var content: some View {
        ZStack {
            switch coordinator.screen {
            case .challenge(let session)?:
                // Keyed on the occurrence: a new backup keeps the view and its state.
                challenge(session)
                    .id(session.ref)
                    .transition(.opacity)
            case .done?, .ended?:
                if let screen = coordinator.screen {
                    ChallengeEndView(
                        screen: screen, sleep: environment.sleep, onClose: { coordinator.closeResult() })
                        .transition(.opacity)
                }
            case nil:
                ActiveAlarmView.background.ignoresSafeArea()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: phase)
        // Kept on the view that stays, so the last of them is felt after the challenge is gone.
        .sensoryFeedback(.success, trigger: phase) { _, new in new.hasPrefix("done") || new.hasSuffix("switched") }
    }

    /// Changes exactly when the screen crossfades: to another screen, or to Tap after the hatch.
    private var phase: String {
        switch coordinator.screen {
        case .challenge(let session)?: session.switchReason == nil ? "challenge" : "challenge.switched"
        case .done?: "done"
        case .ended?: "ended"
        case nil: "none"
        }
    }

    private var isShake: Bool {
        if case .challenge(let session)? = coordinator.screen { return session.type == .shake }
        return false
    }

    /// The accelerometer runs while Shake is on screen and Birdi is in front.
    private func syncShakes() {
        guard isShake else {
            shakes.end()
            return
        }
        let coordinator = coordinator
        shakes.show(
            environment.makeShakeSource, running: coordinator.isSceneActive, onShake: { coordinator.attempt() })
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
            hatch: {
                if let detail = Self.hatchDetail(for: session) {
                    EscapeHatch(
                        secondLine: detail, sleep: environment.sleep,
                        onComplete: { coordinator.switchToTap(.escapeHatch) })
                }
            }
        )
        .sensoryFeedback(.impact(weight: .light), trigger: session.progress)
    }

    @ViewBuilder
    private func area(_ session: ChallengeSession, windowHeight: CGFloat) -> some View {
        switch session.type {
        case .shake:
            ShakeChallengeView(count: session.progress)
        case .tap:
            TapChallengeView(
                windowHeight: windowHeight, movingSeed: Self.isMoving(session) ? session.tapSeed : nil,
                count: session.progress, onTap: { coordinator.attempt() })
        case .mantra, .photoHunt:
            Color.clear
        }
    }

    /// A button that moves after each tap (D-12). After a switch it stays in one place.
    static func isMoving(_ session: ChallengeSession) -> Bool {
        session.type == .tap && session.config.challengeType == .tap && session.config.movingTapTarget
            && !session.isTapFixed
    }

    /// The second line of the escape hatch, or nil on a Tap that stays in place, which is already the fallback.
    static func hatchDetail(for session: ChallengeSession) -> String? {
        if session.type != .tap { return ChallengeText.escapeHatchDetail }
        return isMoving(session) ? ChallengeText.escapeHatchStillDetail : nil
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

/// Owns the accelerometer and the detector while Shake is on screen. Shake to Undo is off for that time, or a
/// shake could bring up an undo alert from an editor underneath.
@MainActor
private final class ShakeRunner {
    private var source: (any ShakeSampling)?
    private var detector = ShakeDetector()
    private var shakeToUndo: Bool?

    func show(_ makeSource: () -> any ShakeSampling, running: Bool, onShake: @escaping () -> Void) {
        if shakeToUndo == nil {
            shakeToUndo = UIApplication.shared.applicationSupportsShakeToEdit
            UIApplication.shared.applicationSupportsShakeToEdit = false
        }
        let source = source ?? makeSource()
        self.source = source
        source.onSample = { [weak self] sample in
            guard let self else { return }
            if detector.ingest(timestamp: sample.timestamp, x: sample.x, y: sample.y, z: sample.z) {
                onShake()
            }
        }
        if running {
            source.start()
        } else {
            source.stop()
        }
    }

    func end() {
        source?.stop()
        source?.onSample = nil
        source = nil
        if let shakeToUndo {
            UIApplication.shared.applicationSupportsShakeToEdit = shakeToUndo
        }
        shakeToUndo = nil
    }
}

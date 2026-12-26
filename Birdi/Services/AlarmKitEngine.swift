import ActivityKit
import AlarmKit
import BirdiShared
import Foundation
import SwiftUI

/// The AlarmKit-backed engine. Every alarm is a one-shot `.fixed(Date)` schedule (DEC-01): Birdi
/// computes the dates itself so a time zone change or DST jump never depends on a system repeat rule.
@MainActor
final class AlarmKitEngine: AlarmEngine {
    var authorization: EngineAuthorization {
        Self.map(AlarmManager.shared.authorizationState)
    }

    func requestAuthorization() async -> EngineAuthorization {
        do {
            return Self.map(try await AlarmManager.shared.requestAuthorization())
        } catch {
            // A failed request leaves the system state as it was; report whatever it is now.
            return authorization
        }
    }

    func schedule(id: UUID, request: EngineAlarmRequest) async throws {
        let alert = Self.makeAlert(title: request.title, hasChallenge: request.metadata.hasChallenge)
        let attributes = AlarmAttributes<BirdiAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert),
            metadata: request.metadata,
            tintColor: .orange
        )
        let sound: AlertConfiguration.AlertSound
        if let toneFileName = request.toneFileName {
            sound = .named(toneFileName)
        } else {
            sound = .default
        }
        // No stop intent: iOS was reported to skip it, so nothing may depend on it.
        let openChallenge = request.metadata.hasChallenge ? OpenChallengeIntent(alarmID: id) : nil
        let configuration = AlarmManager.AlarmConfiguration<BirdiAlarmMetadata>.alarm(
            schedule: .fixed(request.fireDate),
            attributes: attributes,
            secondaryIntent: openChallenge,
            sound: sound
        )
        do {
            _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
        } catch let error as AlarmManager.AlarmError {
            switch error {
            case .maximumLimitReached:
                throw AlarmEngineError.maximumLimitReached
            @unknown default:
                throw AlarmEngineError.other(String(describing: error))
            }
        } catch {
            throw AlarmEngineError.other(String(describing: error))
        }
    }

    func cancel(id: UUID) async {
        try? AlarmManager.shared.cancel(id: id)
    }

    /// Stops the ring. A fixed one-shot alarm is deleted by AlarmKit afterwards (Phase 1 spike), so a failure
    /// here only means the alarm was already stopped elsewhere.
    func stop(id: UUID) async {
        try? AlarmManager.shared.stop(id: id)
    }

    func readLiveAlarms() async throws -> [LiveAlarm] {
        do {
            return try AlarmManager.shared.alarms.map(Self.liveAlarm)
        } catch {
            // Never turn a failed read into an empty list: the scheduler would take it for "no alarms" (WR-02).
            throw AlarmEngineError.other(String(describing: error))
        }
    }

    func authorizationChanges() -> AsyncStream<EngineAuthorization> {
        AsyncStream { continuation in
            let task = Task { @MainActor in
                for await state in AlarmManager.shared.authorizationUpdates {
                    continuation.yield(Self.map(state))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func liveAlarmChanges() -> AsyncStream<[LiveAlarm]> {
        AsyncStream { continuation in
            let task = Task { @MainActor in
                for await alarms in AlarmManager.shared.alarmUpdates {
                    continuation.yield(alarms.map(Self.liveAlarm))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Mapping

    /// iOS 26.1 and later add the initializer without a stop button, because the system supplies one. iOS 26.0
    /// only has the initializer that asks for a stop button, so that is what runs there. An alarm with a challenge
    /// also gets the "Open challenge" button (HS-13), whose `.custom` behavior runs the secondary intent.
    nonisolated static func makeAlert(title: String, hasChallenge: Bool) -> AlarmPresentation.Alert {
        let resource = LocalizedStringResource(stringLiteral: title)
        let openChallenge =
            hasChallenge
            ? AlarmButton(text: "Open challenge", textColor: .white, systemImageName: "figure.walk") : nil
        let behavior: AlarmPresentation.Alert.SecondaryButtonBehavior? = hasChallenge ? .custom : nil
        if #available(iOS 26.1, *) {
            return AlarmPresentation.Alert(
                title: resource, secondaryButton: openChallenge, secondaryButtonBehavior: behavior)
        }
        return AlarmPresentation.Alert(
            title: resource,
            stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.circle"),
            secondaryButton: openChallenge,
            secondaryButtonBehavior: behavior
        )
    }

    nonisolated private static func map(_ state: AlarmManager.AuthorizationState) -> EngineAuthorization {
        switch state {
        case .authorized: return .authorized
        case .denied: return .denied
        case .notDetermined: return .notDetermined
        @unknown default: return .notDetermined
        }
    }

    nonisolated private static func liveAlarm(_ alarm: Alarm) -> LiveAlarm {
        let state: LiveAlarmState
        switch alarm.state {
        case .alerting: state = .alerting
        case .scheduled: state = .scheduled
        default: state = .other
        }
        return LiveAlarm(id: alarm.id, state: state)
    }
}

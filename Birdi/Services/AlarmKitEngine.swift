import ActivityKit
import AlarmKit
import BirdiShared
import Foundation
import SwiftUI

/// The AlarmKit-backed engine. Every alarm is a one-shot `.fixed(Date)` schedule (DEC-01): Birdi
/// computes the dates itself so a time zone change or DST jump never depends on a system repeat rule.
@MainActor
final class AlarmKitEngine: AlarmEngine {
    private var manager: AlarmManager { AlarmManager.shared }

    var authorization: EngineAuthorization {
        Self.map(manager.authorizationState)
    }

    func requestAuthorization() async -> EngineAuthorization {
        do {
            return Self.map(try await manager.requestAuthorization())
        } catch {
            // A failed request leaves the system state as it was; report whatever it is now.
            return authorization
        }
    }

    func schedule(id: UUID, request: EngineAlarmRequest) async throws {
        // The variant without a stop button: the system adds one itself.
        let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: request.title))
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
        let configuration = AlarmManager.AlarmConfiguration<BirdiAlarmMetadata>.alarm(
            schedule: .fixed(request.fireDate),
            attributes: attributes,
            sound: sound
        )
        do {
            _ = try await manager.schedule(id: id, configuration: configuration)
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
        try? manager.cancel(id: id)
    }

    func liveAlarms() async -> [LiveAlarm] {
        let alarms = (try? manager.alarms) ?? []
        return alarms.map(Self.liveAlarm)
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

import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData

/// Keeps the "Are you up?" notifications in step with the Wake-Up Check alarms AlarmKit holds (CHK-01,
/// CHK-02).
///
/// A check is two things that must exist together or not at all (RESEARCH Pitfall 8): the notification at
/// the original time plus the delay, and an AlarmKit alarm 30 seconds later. The alarm is the scheduler's
/// work. This class follows every pass of the scheduler (`AlarmScheduler.afterResync`) and makes the
/// pending notifications match the check alarms the pass left in the store, one for one.
///
/// Checks are only scheduled while notifications are authorized (D-08): `refreshAuthorization` switches
/// `AlarmScheduler.includeWakeUpChecks` on and off with the system's answer, so a denied or revoked
/// permission never leaves a check alarm that the user had no way to answer (threat T-01-27).
@MainActor
@Observable
final class WakeUpCheckCoordinator {
    /// What the system last said about notifications. The editor and Home read it.
    private(set) var authorization: NotificationAuthorization = .notDetermined
    /// The reason the last save failed, or nil when it worked.
    private(set) var lastSaveError: String?
    /// How many times a notification could not be added and its check alarm was cancelled instead.
    private(set) var failedAddCount = 0

    @ObservationIgnored private weak var services: AppServices?
    @ObservationIgnored private let notifier: any WakeUpCheckNotifier
    @ObservationIgnored private let defaults: UserDefaults

    init(services: AppServices, notifier: any WakeUpCheckNotifier, defaults: UserDefaults) {
        self.services = services
        self.notifier = notifier
        self.defaults = defaults
    }

    // MARK: Authorization (D-08)

    /// Reads the system's answer and sets whether the scheduler plans Wake-Up Checks. Called before the
    /// launch resync, before every later resync the app lifecycle starts, and when a check is confirmed.
    func refreshAuthorization() async {
        apply(await notifier.authorization())
    }

    /// Asks for notification permission, which the editor does the moment the user turns a check on.
    @discardableResult
    func requestAuthorization() async -> NotificationAuthorization {
        let current = await notifier.authorization()
        guard current == .notDetermined else {
            apply(current)
            return current
        }
        let answer = await notifier.requestAuthorization()
        apply(answer)
        return answer
    }

    private func apply(_ state: NotificationAuthorization) {
        authorization = state
        services?.scheduler.includeWakeUpChecks = (state == .authorized)
    }

    // MARK: Sync (CHK-02)

    /// Makes the pending notifications match the Wake-Up Check alarms in `entries`.
    ///
    /// - A pending check notification with no check alarm behind it is removed (the check was turned off,
    ///   answered, or its alarm deleted).
    /// - A check alarm with no pending notification gets one, unless its time has already passed (it was
    ///   shown, and showing it again would be a second prompt).
    /// - When a notification cannot be added, that check's AlarmKit alarm is cancelled, so the user is never
    ///   woken by a check they had no chance to answer. The next resync tries the pair again.
    ///
    /// Running it twice with the same entries adds and removes nothing.
    func sync(entries: [ScheduledOccurrence]) async {
        guard let services else { return }
        let now = services.scheduler.now()

        var desired: [String: (notification: CheckNotification, entry: ScheduledOccurrence)] = [:]
        for entry in entries where entry.occurrence.kind == .wakeUpCheck {
            let occurrence = entry.occurrence
            let notification = CheckNotification(
                alarmID: occurrence.alarmID,
                originalFireDate: occurrence.originalFireDate,
                // The alarm rings 30 s after the notification, so this is the original time plus the delay.
                notifyAt: occurrence.fireDate.addingTimeInterval(-WakeUpCheckTiming.alarmOffsetSeconds)
            )
            desired[notification.id] = (notification, entry)
        }

        let pending = await notifier.pendingCheckIDs()

        let stale = pending.subtracting(desired.keys)
        if !stale.isEmpty {
            notifier.remove(ids: stale)
        }

        guard authorization == .authorized else { return }
        let missing = desired.values
            .filter { !pending.contains($0.notification.id) && $0.notification.notifyAt > now }
            .sorted { $0.notification.notifyAt < $1.notification.notifyAt }
        for item in missing {
            do {
                try await notifier.add(item.notification)
            } catch {
                failedAddCount += 1
                await services.engine.cancel(id: item.entry.alarmKitID)
            }
        }
    }
}

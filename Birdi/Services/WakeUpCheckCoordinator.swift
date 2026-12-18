import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData

/// An in-app message about a Wake-Up Check that could not run because notifications are off (CHK-01).
struct WakeUpCheckNotice: Identifiable, Equatable, Sendable {
    let alarmID: UUID
    /// The primary alarm's fire date, which the check is keyed to.
    let originalFireDate: Date
    let text: String

    /// Stable across launches: it is what a dismissal is stored under.
    var id: String {
        "\(alarmID.uuidString).\(Int(originalFireDate.timeIntervalSince1970.rounded(.down)))"
    }
}

/// Keeps the "Are you up?" notifications in step with the Wake-Up Check alarms AlarmKit holds (CHK-01,
/// CHK-02).
///
/// A check is two things that must exist together or not at all (RESEARCH Pitfall 8): the notification at
/// the original time plus the delay, and an AlarmKit alarm 60 seconds later. The alarm is the scheduler's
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
    /// Notices the user dismissed, oldest first. Only the newest `dismissedNoticeLimit` are kept.
    private(set) var dismissedNoticeKeys: [String]

    static let dismissedNoticesDefaultsKey = "birdi.dismissedCheckNotices.v1"
    static let dismissedNoticeLimit = 50
    /// A notice is offered for a check that should have run in the last day.
    static let noticeLookback: TimeInterval = 24 * 60 * 60

    @ObservationIgnored private weak var services: AppServices?
    @ObservationIgnored private let notifier: any WakeUpCheckNotifier
    @ObservationIgnored private let defaults: UserDefaults

    init(services: AppServices, notifier: any WakeUpCheckNotifier, defaults: UserDefaults) {
        self.services = services
        self.notifier = notifier
        self.defaults = defaults
        self.dismissedNoticeKeys = defaults.stringArray(forKey: Self.dismissedNoticesDefaultsKey) ?? []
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
                // The alarm rings 60 s after the notification, so this is the original time plus the delay.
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

    // MARK: Confirm (CHK-02)

    /// A tap on "I'm up", or on the notification itself. Malformed `userInfo` is ignored.
    func confirm(userInfo: [AnyHashable: Any]) async {
        guard let payload = WakeUpCheckPayload(userInfo: userInfo) else { return }
        await confirm(payload)
    }

    /// Confirms one check: cancels its AlarmKit alarm, records that the user passed, and resyncs.
    ///
    /// Everything it trusts comes from the local data. The payload names an alarm and an original time, and
    /// nothing else; the AlarmKit ID to cancel is looked up in the store by alarm, original time and kind, so
    /// a forged payload can never cancel a primary alarm or an alarm Birdi did not schedule (threat T-01-26).
    ///
    /// The check runs once only: when the record already holds an answer (passed, or failed because the
    /// alarm rang), nothing changes. The record is written before the first suspension point, so a second
    /// confirmation that arrives while this one waits on AlarmKit sees the answer and stops.
    func confirm(_ payload: WakeUpCheckPayload) async {
        guard let services else { return }
        let context = services.container.mainContext

        let alarms = (try? context.fetch(FetchDescriptor<WakeAlarm>())) ?? []
        guard alarms.contains(where: { $0.id == payload.alarmID }) else { return }

        let existing = (try? context.fetch(
            WakeRecord.matching(alarmID: payload.alarmID, scheduledTime: payload.originalFireDate)
        ))?.first
        if let existing, existing.wakeUpCheckPassed != nil { return }

        let entry = services.scheduler.scheduledEntries().first {
            $0.occurrence.kind == .wakeUpCheck
                && $0.occurrence.alarmID == payload.alarmID
                && $0.occurrence.originalFireDate == payload.originalFireDate
        }
        // A check that is neither scheduled nor recorded is not one Birdi knows about (a stale or forged
        // notification), so there is nothing to confirm.
        guard entry != nil || existing != nil else { return }

        let record: WakeRecord
        if let existing {
            record = existing
        } else {
            // The primary has rung but its record is not written yet. The recorder finds this row by alarm
            // and time later and adds nothing to it.
            record = WakeRecord(
                alarmID: payload.alarmID,
                scheduledTime: payload.originalFireDate,
                dismissedTime: payload.originalFireDate,
                dismissedEarly: false
            )
            context.insert(record)
        }
        record.wakeUpCheckPassed = true
        do {
            try context.save()
            lastSaveError = nil
        } catch {
            lastSaveError = error.localizedDescription
        }

        if let entry {
            await services.engine.cancel(id: entry.alarmKitID)
        }
        notifier.remove(
            ids: [CheckNotification.id(alarmID: payload.alarmID, originalFireDate: payload.originalFireDate)]
        )

        // The app may have been launched only for this tap, in which case nothing has read the notification
        // permission yet and the pass below would plan no checks at all and cancel the others.
        await refreshAuthorization()
        // The check is now answered, so the pass does not schedule it again.
        await services.scheduler.resyncAll(reason: .alarmEvent)
    }

    // MARK: Denied-notifications notices (CHK-01)

    /// One notice for each Wake-Up Check that could not run in the last 24 hours: the alarm has the check on,
    /// it rang, the record holds no answer, and notifications are off. Newest first, without the ones the
    /// user dismissed. Nothing shows while notifications are allowed.
    func pendingNotices() -> [WakeUpCheckNotice] {
        guard let services else { return [] }
        let context = services.container.mainContext
        let records = (try? context.fetch(FetchDescriptor<WakeRecord>())) ?? []
        let alarms = (try? context.fetch(FetchDescriptor<WakeAlarm>())) ?? []
        return pendingNotices(records: records, alarms: alarms)
    }

    /// The same, from rows the caller already has. Home passes its `@Query` results, so the list redraws when
    /// the history changes.
    func pendingNotices(records: [WakeRecord], alarms: [WakeAlarm]) -> [WakeUpCheckNotice] {
        guard authorization == .denied, let services else { return [] }
        let now = services.scheduler.now()
        let calendar = services.scheduler.calendar()
        let cutoff = now.addingTimeInterval(-Self.noticeLookback)
        let checkAlarmIDs = Set(alarms.filter(\.wakeUpCheckEnabled).map(\.id))

        var seen = Set<String>()
        var notices: [WakeUpCheckNotice] = []
        for record in records.sorted(by: { $0.scheduledTime > $1.scheduledTime }) {
            guard
                record.wakeUpCheckPassed == nil,
                record.scheduledTime >= cutoff,
                record.scheduledTime <= now,
                checkAlarmIDs.contains(record.alarmID)
            else { continue }
            let notice = WakeUpCheckNotice(
                alarmID: record.alarmID,
                originalFireDate: record.scheduledTime,
                text: "Your Wake-Up Check after the \(Self.timeText(record.scheduledTime, calendar: calendar)) "
                    + "alarm did not run because notifications are off."
            )
            guard !dismissedNoticeKeys.contains(notice.id), seen.insert(notice.id).inserted else { continue }
            notices.append(notice)
        }
        return notices
    }

    /// Hides one notice for good, remembering the newest 50 dismissals.
    func dismissNotice(_ notice: WakeUpCheckNotice) {
        guard !dismissedNoticeKeys.contains(notice.id) else { return }
        dismissedNoticeKeys.append(notice.id)
        if dismissedNoticeKeys.count > Self.dismissedNoticeLimit {
            dismissedNoticeKeys.removeFirst(dismissedNoticeKeys.count - Self.dismissedNoticeLimit)
        }
        defaults.set(dismissedNoticeKeys, forKey: Self.dismissedNoticesDefaultsKey)
    }

    /// The alarm time as the user sees it, in the scheduler's calendar and locale: "7:00 AM".
    private static func timeText(_ date: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale ?? .current
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

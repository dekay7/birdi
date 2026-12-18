import BirdiCore
import BirdiShared
import Foundation
import Observation
import SwiftData

/// Tells the user when a time zone change moves an alarm to another day (SCHED-03).
///
/// Birdi keeps an alarm at the same wall-clock time when the zone changes, so a one-time alarm whose time
/// has already passed in the new zone moves to the next day and does not move back when the zone is
/// restored. That must not be silent: this class finds those alarms, keeps one notice that Home shows as a
/// banner, and posts one local notification per change. It moves no alarm and calls no scheduler method.
///
/// It compares the zone it stored last time with the zone now, so it does not depend on iOS delivering
/// `NSSystemTimeZoneDidChange` to a suspended app: the next launch, foreground or background refresh finds
/// the change instead. The stored zone is updated before anything else happens, so repeated checks, a
/// foreground right after the event and a relaunch give no second notice and no second notification.
///
/// It reads the notification permission and never asks for it, because the single permission request stays
/// in the Wake-Up Check toggle (D-08). Without permission the banner still shows.
@MainActor
@Observable
final class TimeZoneChangeCoordinator {
    static let lastSeenZoneKey = "birdi.lastSeenTimeZone.v1"
    static let noticeKey = "birdi.timeZoneNotice.v1"
    static let notificationIDPrefix = "birdi.timezone."

    /// The notice Home shows, or nil. Use `visibleNotice()` to leave out changes whose new ring has passed.
    private(set) var notice: TimeZoneChangeNotice?
    /// The reason the last notification could not be posted, or nil. A failed post is not retried.
    private(set) var lastNotificationError: String?
    /// The notification the latest change started. Tests await it; no resync ever does (threat T-01-37).
    @ObservationIgnored private(set) var lastPostTask: Task<Void, Never>?

    @ObservationIgnored private weak var services: AppServices?
    @ObservationIgnored private let notifier: any TimeZoneNoticeNotifier
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let locale: Locale

    init(
        services: AppServices,
        notifier: any TimeZoneNoticeNotifier,
        defaults: UserDefaults,
        locale: Locale = .autoupdatingCurrent
    ) {
        self.services = services
        self.notifier = notifier
        self.defaults = defaults
        self.locale = locale
        // A stored notice that does not decode counts as none (threat T-01-36).
        if
            let data = defaults.data(forKey: Self.noticeKey),
            let stored = try? JSONDecoder().decode(TimeZoneChangeNotice.self, from: data)
        {
            self.notice = stored
        } else {
            self.notice = nil
        }
    }

    // MARK: Check

    /// Compares the stored zone with the zone now. Synchronous, so a trigger can call it before it starts its
    /// resync pass. Returns the notification task when a change made a notice, and the caller never waits
    /// for it: a slow notification center must not delay rescheduling the alarms.
    @discardableResult
    func checkForChange() -> Task<Void, Never>? {
        guard let services else { return nil }
        let now = services.scheduler.now()
        let calendar = services.scheduler.calendar()
        let currentIdentifier = calendar.timeZone.identifier

        // A notice whose alarms have all rung is finished.
        if let notice, notice.active(at: now) == nil {
            setNotice(nil)
        }

        // First launch: remember the zone, nothing to compare. Otherwise store the new zone before anything
        // else, so a repeat or a second check in the same turn finds it equal.
        guard let storedIdentifier = defaults.string(forKey: Self.lastSeenZoneKey) else {
            defaults.set(currentIdentifier, forKey: Self.lastSeenZoneKey)
            return nil
        }
        guard storedIdentifier != currentIdentifier else { return nil }
        defaults.set(currentIdentifier, forKey: Self.lastSeenZoneKey)

        // A stored zone this system does not know is treated as absent (threat T-01-36).
        guard let oldZone = TimeZone(identifier: storedIdentifier) else { return nil }
        var oldCalendar = calendar
        oldCalendar.timeZone = oldZone
        var newCalendar = calendar
        newCalendar.timeZone = calendar.timeZone

        // With ringing off or alarm permission denied no alarm will ring, and Home already says so.
        guard services.settings.ringAlarmsOnThisDevice, services.scheduler.authorization != .denied else {
            setNotice(nil)
            return nil
        }

        let alarms = (try? services.container.mainContext.fetch(FetchDescriptor<WakeAlarm>())) ?? []
        var labels: [UUID: String] = [:]
        for alarm in alarms where labels[alarm.id] == nil {
            labels[alarm.id] = alarm.label
        }
        let changes = timeZoneRingChanges(
            specs: alarms.map(\.spec),
            labels: labels,
            now: now,
            oldCalendar: oldCalendar,
            newCalendar: newCalendar,
            handled: services.scheduler.handledProvider()
        )
        // The newest zone change always replaces the older notice; a change that moved nothing clears it.
        let made = TimeZoneChangeNotice.make(
            changes: changes,
            detectedAt: now,
            oldZoneIdentifier: storedIdentifier,
            newZoneIdentifier: currentIdentifier
        )
        setNotice(made)
        guard let made else { return nil }

        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.post(made)
        }
        lastPostTask = task
        return task
    }

    /// The notice with only the changes whose new ring is still ahead, judged by the scheduler's clock.
    func visibleNotice() -> TimeZoneChangeNotice? {
        guard let services else { return nil }
        return notice?.active(at: services.scheduler.now())
    }

    /// Hides the notice for good. It moves no alarm and calls no scheduler method.
    func dismiss() {
        setNotice(nil)
    }

    // MARK: Private

    private func setNotice(_ value: TimeZoneChangeNotice?) {
        notice = value
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: Self.noticeKey)
        } else {
            defaults.removeObject(forKey: Self.noticeKey)
        }
    }

    /// One notification per change, only when the user already allowed notifications. A failure is recorded
    /// and not retried.
    private func post(_ notice: TimeZoneChangeNotice) async {
        guard await notifier.isAuthorized() else { return }
        do {
            try await notifier.post(
                id: Self.notificationIDPrefix + notice.id,
                title: notice.notificationTitle,
                body: notice.notificationBody(locale: locale)
            )
            lastNotificationError = nil
        } catch {
            lastNotificationError = error.localizedDescription
        }
    }
}

import Foundation

// What Home tells the person about the schedule (SCHED-07), as one rule. The app maps the scheduler's state
// into `scheduleStatus` and shows `message`, so the order of the banners and every word of them are tested
// on Linux. This file reads no clock and no `TimeZone.current`.

/// Why a resync pass stopped without changing anything.
///
/// A pass that cannot trust its input does nothing at all: it cancels no alarm, schedules none, sweeps no
/// orphan and saves nothing to the per-device store. The alarms Birdi already scheduled keep ringing.
public enum ResyncPause: Sendable, Hashable {
    /// Birdi could not open its on-disk alarm store and is running from an empty in-memory one.
    case storageUnavailable
    /// Reading the saved alarms threw, so the list of alarms is unknown.
    case fetchFailed
    /// Reading the alarm list from iOS threw, so what AlarmKit holds is unknown.
    case alarmKitReadFailed
}

/// The one thing Home says about the schedule, if anything.
public enum ScheduleStatus: Sendable, Hashable {
    case paused(ResyncPause)
    case denied
    case ringOff
    case limitReached
    case schedulingError

    public var message: String {
        switch self {
        case .paused(.storageUnavailable):
            "Alarm scheduling is paused. Birdi could not open your saved alarms. Nothing was deleted, and alarms Birdi already scheduled still ring. Anything you add or change now will not ring and will be lost when you close Birdi. Close and reopen Birdi to try again."
        case .paused(.fetchFailed):
            "Alarm scheduling is paused. Birdi could not read your saved alarms just now. Nothing was deleted, and alarms Birdi already scheduled still ring. It will try again the next time you open the app."
        case .paused(.alarmKitReadFailed):
            "Alarm scheduling is paused. Birdi could not read the alarm list from iOS just now. Nothing was changed, and alarms Birdi already scheduled still ring. It will try again the next time you open the app."
        case .denied:
            "Alarms are off for Birdi. Your alarms cannot ring until you turn them on in iOS Settings."
        case .ringOff:
            "Alarms will not ring on this device. Turn on Ring Alarms on This Device in Settings."
        case .limitReached:
            "Birdi scheduled your nearest alarms. More are added as days pass."
        case .schedulingError:
            "Birdi could not schedule some alarms. It will try again the next time you open the app."
        }
    }
}

/// The status Home shows, most serious first: a pause, denied permission, Ring Alarms off, the limit, then
/// a scheduling error. Nil means there is nothing to say.
///
/// A pause is first because it means Birdi stopped changing the schedule since it could not trust its data,
/// and the person must not be left looking at a lesser banner while that is true.
public func scheduleStatus(
    pause: ResyncPause?,
    alarmPermissionDenied: Bool,
    ringAlarmsOnThisDevice: Bool,
    limitReached: Bool,
    schedulingError: Bool
) -> ScheduleStatus? {
    if let pause { return .paused(pause) }
    if alarmPermissionDenied { return .denied }
    if !ringAlarmsOnThisDevice { return .ringOff }
    if limitReached { return .limitReached }
    if schedulingError { return .schedulingError }
    return nil
}

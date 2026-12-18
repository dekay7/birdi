import Foundation

/// Wake-Up Check configuration (D-07).
public enum WakeUpCheckTiming {
    /// Delay options offered in the picker, in minutes.
    public static let delayOptions: [Int] = [3, 5, 10, 15]
    public static let defaultDelay = 5
    /// The pre-scheduled alarm rings this long after the "Are you up?" notification.
    public static let alarmOffsetSeconds: TimeInterval = 30

    /// Returns `minutes` when it is one of `delayOptions`, otherwise `defaultDelay`.
    public static func normalizedDelay(_ minutes: Int) -> Int {
        delayOptions.contains(minutes) ? minutes : defaultDelay
    }
}

/// Notification time (T + delay) and the backup alarm time (30 s after the notification) for a Wake-Up Check.
/// Both are elapsed offsets from an absolute instant, so `addingTimeInterval` is correct across DST.
public func wakeUpCheckTimes(originalFire: Date, delayMinutes: Int) -> (notifyAt: Date, alarmAt: Date) {
    let delay = WakeUpCheckTiming.normalizedDelay(delayMinutes)
    let notifyAt = originalFire.addingTimeInterval(Double(delay) * 60)
    let alarmAt = notifyAt.addingTimeInterval(WakeUpCheckTiming.alarmOffsetSeconds)
    return (notifyAt, alarmAt)
}

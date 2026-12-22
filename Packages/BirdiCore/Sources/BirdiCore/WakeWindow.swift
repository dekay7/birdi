import Foundation

/// Where "now" sits relative to the wake window.
public enum WakePhase: Equatable, Sendable {
    case waiting
    case ramping
    case finished
}

/// The stretch of time before an alarm in which the sunrise runs. It is a pure value: every answer is a
/// function of the `now` you pass in, so nothing is accumulated and a late entry lands on the right value.
public struct WakeWindow: Equatable, Sendable {
    public let start: Date
    public let fireDate: Date

    public init(start: Date, fireDate: Date) {
        self.start = start
        self.fireDate = fireDate
    }

    /// The window for an occurrence firing at `fireDate`. It starts where the I'm Up window starts: the sunrise
    /// duration before the alarm when sunrise is on, else the fixed 30 minutes (research decision D5), so the
    /// pre-alarm audio can use the same window with sunrise off.
    public init(fireDate: Date, spec: AlarmSpec) {
        self.init(start: imUpWindowStart(fireDate: fireDate, spec: spec), fireDate: fireDate)
    }

    /// 0 at and before the start, 1 at and after the alarm, linear in between.
    public func progress(at now: Date) -> Double {
        let length = fireDate.timeIntervalSince(start)
        guard length > 0 else { return now >= fireDate ? 1 : 0 }
        return min(max(now.timeIntervalSince(start) / length, 0), 1)
    }

    /// How long the clock takes to fade out at the start of the ramp, in seconds (D-04).
    public static let clockFadeSeconds = 30

    /// How visible the dim clock is: 1 until the window starts, then a linear fade to 0 over the first
    /// `clockFadeSeconds` of the ramp, and 0 from then on, so the screen becomes one flat wash (D-04).
    public func clockOpacity(at now: Date) -> Double {
        let elapsed = now.timeIntervalSince(start)
        guard elapsed > 0 else { return 1 }
        return min(max(1 - elapsed / Double(Self.clockFadeSeconds), 0), 1)
    }

    /// Waiting before the start, ramping from the start until the alarm, finished from the alarm on.
    public func phase(at now: Date) -> WakePhase {
        if now < start { return .waiting }
        if now < fireDate { return .ramping }
        return .finished
    }
}

/// Decides which ticks send a light update (SUN-03, D-09): one while ramping at most every 12 seconds (inside
/// the 10 to 15 second band), plus one final update at the alarm time. Waiting ticks never send.
public struct LightThrottle: Equatable, Sendable {
    /// Seconds between two updates while ramping.
    public static let interval: TimeInterval = 12

    private var lastSent: Date?
    private var sentFinal = false

    public init() {}

    /// Whether this tick should send an update. Call it once per tick: asking records the send.
    public mutating func shouldSend(at now: Date, phase: WakePhase) -> Bool {
        switch phase {
        case .waiting:
            return false
        case .ramping:
            // A clock that moved backwards (elapsed below 0) sends at once instead of stalling the lights.
            if let lastSent {
                let elapsed = now.timeIntervalSince(lastSent)
                if elapsed >= 0 && elapsed < Self.interval { return false }
            }
            lastSent = now
            return true
        case .finished:
            // The one final update at the alarm time, even right after a ramping send.
            guard !sentFinal else { return false }
            sentFinal = true
            lastSent = now
            return true
        }
    }
}

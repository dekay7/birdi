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

    public init(fireDate: Date, spec: AlarmSpec) {
        self.init(start: fireDate, fireDate: fireDate)
    }

    public func progress(at now: Date) -> Double { -1 }

    public func phase(at now: Date) -> WakePhase { .finished }
}

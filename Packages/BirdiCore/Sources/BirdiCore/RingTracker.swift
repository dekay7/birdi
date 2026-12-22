import Foundation

/// Placeholder so the tests compile and fail on their assertions. Replaced by the real tracker next.
public struct RingTracker: Sendable {
    public enum Event: Equatable, Sendable {
        case began(UUID)
        case ended(UUID)
    }

    public init() {}

    public mutating func ingest(_ live: [LiveAlarm], targets: [UUID: Date], now: Date) -> [Event] {
        []
    }
}

import Foundation

// Placeholder so the tests fail on their assertions; the real drift arrives in the next commit.

public struct DriftOffset: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public enum ClockDrift {
    public static let radius = 8.0

    public static func minuteIndex(for date: Date) -> Int {
        0
    }

    public static func offset(forMinute index: Int) -> DriftOffset {
        DriftOffset(x: 0, y: 0)
    }
}

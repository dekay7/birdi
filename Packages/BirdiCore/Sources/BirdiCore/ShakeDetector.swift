import Foundation

public struct ShakeDetector: Sendable {
    public static let threshold = 2.0
    public static let rearm = 1.3
    public static let minimumInterval = 0.25

    public init() {}

    public mutating func ingest(timestamp: TimeInterval, x: Double, y: Double, z: Double) -> Bool { false }
}

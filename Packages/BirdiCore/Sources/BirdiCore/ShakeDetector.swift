import Foundation

/// Counts shakes from raw accelerometer samples (HS-03). Raw accelerometer data needs no Motion permission.
///
/// The three numbers are starting values and are tuned on the phone in plan 03-18. It is pure: the caller passes
/// each sample with its timestamp.
public struct ShakeDetector: Sendable {
    /// Magnitude in g, gravity included, at which a shake counts.
    public static let threshold = 2.0
    /// The magnitude has to fall below this before the next shake can count.
    public static let rearm = 1.3
    /// Seconds between two counts, at least.
    public static let minimumInterval = 0.25

    private var isArmed = true
    private var lastSample = -TimeInterval.infinity
    private var lastCount = -TimeInterval.infinity

    public init() {}

    /// Folds one sample in and returns true when it is a new shake. A sample with a value that is not finite, or
    /// older than the one before, is ignored.
    public mutating func ingest(timestamp: TimeInterval, x: Double, y: Double, z: Double) -> Bool {
        let magnitude = (x * x + y * y + z * z).squareRoot()
        guard magnitude.isFinite, timestamp.isFinite, timestamp >= lastSample else { return false }
        lastSample = timestamp
        if magnitude < ShakeDetector.rearm { isArmed = true }
        guard isArmed, magnitude >= ShakeDetector.threshold,
            timestamp - lastCount >= ShakeDetector.minimumInterval
        else { return false }
        isArmed = false
        lastCount = timestamp
        return true
    }
}

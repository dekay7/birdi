import CoreMotion
import Foundation

// Accelerometer samples behind a seam (HS-03). The Shake challenge only ever talks to a `ShakeSampling`, so it
// runs in CI against `FakeShakeSource`. Only raw accelerometer data is read, which needs no Motion permission.

/// One raw accelerometer reading, in g, gravity included. The timestamp is in seconds since the device started.
struct MotionSample: Sendable, Equatable {
    var timestamp: TimeInterval
    var x: Double
    var y: Double
    var z: Double
}

@MainActor
protocol ShakeSampling: AnyObject {
    var isAvailable: Bool { get }
    /// Called on the main actor, between `start()` and `stop()` only.
    var onSample: ((MotionSample) -> Void)? { get set }
    func start()
    func stop()
}

/// The device's accelerometer at 50 Hz.
@MainActor
final class CoreMotionShakeSource: ShakeSampling {
    static let interval: TimeInterval = 1.0 / 50

    var onSample: ((MotionSample) -> Void)?

    private let manager = CMMotionManager()
    private let queue = OperationQueue()
    private var isRunning = false

    init() {
        queue.maxConcurrentOperationCount = 1
    }

    var isAvailable: Bool { manager.isAccelerometerAvailable }

    func start() {
        guard !isRunning, isAvailable else { return }
        isRunning = true
        manager.accelerometerUpdateInterval = Self.interval
        // `@Sendable` keeps the handler off the main actor: Core Motion calls it on `queue`. Only plain values
        // leave it, and the main queue keeps them in order.
        manager.startAccelerometerUpdates(to: queue) { @Sendable [weak self] data, _ in
            guard let data else { return }
            let sample = MotionSample(
                timestamp: data.timestamp, x: data.acceleration.x, y: data.acceleration.y, z: data.acceleration.z)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.deliver(sample) }
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        manager.stopAccelerometerUpdates()
    }

    /// A sample that was already on its way when `stop()` ran is dropped.
    private func deliver(_ sample: MotionSample) {
        guard isRunning else { return }
        onSample?(sample)
    }
}

/// Samples sent by hand, for tests and previews.
@MainActor
final class FakeShakeSource: ShakeSampling {
    var isAvailable = true
    var onSample: ((MotionSample) -> Void)?
    private(set) var isRunning = false
    private var clock: TimeInterval = 0

    nonisolated init() {}

    func start() {
        isRunning = true
    }

    func stop() {
        isRunning = false
    }

    func emit(_ sample: MotionSample) {
        guard isRunning else { return }
        onSample?(sample)
    }

    /// `count` shakes, each a hard sample followed by a resting one, far enough apart to count.
    func emitShakes(_ count: Int) {
        for _ in 0..<count {
            clock += 0.3
            emit(MotionSample(timestamp: clock, x: 3, y: 0, z: 0))
            clock += 0.3
            emit(MotionSample(timestamp: clock, x: 0, y: 0, z: 1))
        }
    }
}

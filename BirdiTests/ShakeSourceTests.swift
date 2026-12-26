import BirdiCore
import XCTest

@testable import Birdi

/// Motion samples behind their seam (HS-03): the fake drives a `ShakeDetector` as the phone would.
@MainActor
final class ShakeSourceTests: XCTestCase {
    private var detector = ShakeDetector()
    private var shakes = 0
    private var samples = 0

    private func listen(to source: any ShakeSampling) {
        source.onSample = { [self] sample in
            samples += 1
            if detector.ingest(timestamp: sample.timestamp, x: sample.x, y: sample.y, z: sample.z) {
                shakes += 1
            }
        }
    }

    func testTenEmittedShakesCountAsTen() {
        let source = FakeShakeSource()
        listen(to: source)
        source.start()
        source.emitShakes(10)
        XCTAssertEqual(shakes, 10)
    }

    func testShakesKeepCountingAcrossBursts() {
        let source = FakeShakeSource()
        listen(to: source)
        source.start()
        source.emitShakes(3)
        source.emitShakes(2)
        XCTAssertEqual(shakes, 5)
    }

    func testNothingArrivesBeforeStartOrAfterStop() {
        let source = FakeShakeSource()
        listen(to: source)
        source.emitShakes(2)
        XCTAssertEqual(samples, 0)
        source.start()
        source.stop()
        source.stop()
        source.emitShakes(2)
        XCTAssertEqual(samples, 0)
    }

    func testStartingTwiceDeliversEachSampleOnce() {
        let source = FakeShakeSource()
        listen(to: source)
        source.start()
        source.start()
        source.emit(MotionSample(timestamp: 1, x: 0, y: 0, z: 1))
        XCTAssertEqual(samples, 1)
    }

    /// The simulator has no accelerometer.
    func testTheRealSourceStartsAndStopsSafelyWithoutAnAccelerometer() {
        let source = CoreMotionShakeSource()
        XCTAssertFalse(source.isAvailable)
        source.start()
        source.start()
        source.stop()
        source.stop()
    }
}

import Foundation
import Testing
@testable import BirdiCore

@Suite("Shake detector (HS-03)")
struct ShakeDetectorTests {
    /// Feeds one sample with the given magnitude on the x axis.
    private func feed(_ detector: inout ShakeDetector, _ magnitude: Double, at time: TimeInterval) -> Bool {
        detector.ingest(timestamp: time, x: magnitude, y: 0, z: 0)
    }

    private func count(_ samples: [(TimeInterval, Double)]) -> Int {
        var detector = ShakeDetector()
        return samples.filter { feed(&detector, $0.1, at: $0.0) }.count
    }

    @Test func aPhoneAtRestCountsNothing() {
        var detector = ShakeDetector()
        var counted = 0
        for i in 0..<1000 where detector.ingest(timestamp: Double(i) * 0.02, x: 0, y: 0, z: -1) { counted += 1 }
        #expect(counted == 0)
    }

    @Test func theThresholdIsTwoG() {
        #expect(count([(0, 2.0)]) == 1)
        #expect(count([(0, 1.99)]) == 0)
    }

    @Test func theMagnitudeUsesAllThreeAxes() {
        var detector = ShakeDetector()
        let counted = detector.ingest(timestamp: 0, x: -1.2, y: 1.2, z: -1.2)
        #expect(counted)
    }

    @Test func aPeakHeldCountsOnce() {
        #expect(count((0..<20).map { (Double($0) * 0.02, 2.5) }) == 1)
    }

    @Test func onlyAFallBelowTheRearmLevelArmsAgain() {
        #expect(count([(0, 2.5), (0.5, 1.3), (1.0, 2.5)]) == 1)
        #expect(count([(0, 2.5), (0.5, 1.29), (1.0, 2.5)]) == 2)
    }

    @Test func countsAreAtLeastAQuarterSecondApart() {
        #expect(count([(0, 2.5), (0.1, 1.0), (0.24, 2.5)]) == 1)
        #expect(count([(0, 2.5), (0.1, 1.0), (0.25, 2.5)]) == 2)
    }

    @Test func badSamplesAreIgnoredAndDoNotRearm() {
        var detector = ShakeDetector()
        let first = feed(&detector, 2.5, at: 10)
        #expect(first)
        for bad in [Double.nan, .infinity, -.infinity] {
            let badMagnitude = feed(&detector, bad, at: 11)
            let badTime = detector.ingest(timestamp: bad, x: 0, y: 0, z: 1)
            #expect(!badMagnitude && !badTime)
        }
        // A sample from the past does not re-arm either.
        let past = feed(&detector, 1.0, at: 9)
        let after = feed(&detector, 2.5, at: 12)
        #expect(!past && !after)
    }

    @Test func fiftyCleanShakesAtFiftyHertzCountFifty() {
        // 25 samples per shake: a few at the peak, the rest at rest.
        let samples = (0..<1250).map { (Double($0) / 50, $0 % 25 < 3 ? 3.0 : 1.0) }
        #expect(count(samples) == 50)
    }
}

import Foundation
import Testing
@testable import BirdiCore

// The sunrise ramp as pure functions (SUN-01, D-01, D-02). Nothing here reads Date() or TimeZone.current.

@Suite("Sunrise curve (SUN-01)")
struct SunriseCurveTests {
    @Test("eased is 0 at the start, exactly 1 at the end, and clamps outside 0...1")
    func easedEndpointsAndClamp() {
        #expect(SunriseCurve.eased(0) == 0)
        #expect(SunriseCurve.eased(1) == 1)
        #expect(SunriseCurve.eased(-0.5) == 0)
        #expect(SunriseCurve.eased(1.5) == 1)
        #expect(SunriseCurve.eased(-.infinity) == 0)
    }

    @Test("the curve stays very dim for the first third: about 3.7 percent")
    func easedIsSlowAtFirst() {
        #expect(abs(SunriseCurve.eased(1.0 / 3.0) - 0.037) < 0.001)
        #expect(abs(SunriseCurve.eased(2.0 / 3.0) - 0.296) < 0.001)
        #expect(SunriseCurve.eased(0.5) == 0.125)
    }

    @Test("the curve only ever rises")
    func easedIsStrictlyIncreasing() {
        var previous = SunriseCurve.eased(0)
        for step in 1...1000 {
            let value = SunriseCurve.eased(Double(step) / 1000)
            #expect(value > previous, "step \(step) did not rise")
            previous = value
        }
    }

    @Test("kelvin runs from 1800 to 5500 along the same curve")
    func kelvinFollowsTheCurve() {
        #expect(SunriseCurve.startKelvin == 1800)
        #expect(SunriseCurve.endKelvin == 5500)
        #expect(SunriseCurve.kelvin(at: 0) == 1800)
        #expect(SunriseCurve.kelvin(at: 1) == 5500)
        #expect(abs(SunriseCurve.kelvin(at: 0.5) - (1800 + 3700 * 0.125)) < 0.0001)
    }

    @Test("Kelvin to RGB matches the published blackbody values within one step")
    func rgbAtThreeTemperatures() {
        let cases: [(kelvin: Double, red: Double, green: Double, blue: Double)] = [
            (1800, 255, 126, 0),
            (4000, 255, 206, 166),
            (5500, 255, 237, 222),
            // The value the tempergb crate documents for 2500 K, the research cross-check.
            (2500, 255, 159, 70),
        ]
        for c in cases {
            let rgb = SunriseCurve.rgb(kelvin: c.kelvin)
            #expect(abs(rgb.red - c.red) <= 1, "red at \(c.kelvin) K was \(rgb.red)")
            #expect(abs(rgb.green - c.green) <= 1, "green at \(c.kelvin) K was \(rgb.green)")
            #expect(abs(rgb.blue - c.blue) <= 1, "blue at \(c.kelvin) K was \(rgb.blue)")
        }
    }

    @Test("every channel stays inside 0...255 for any temperature")
    func rgbIsClamped() {
        for kelvin in stride(from: 500.0, through: 50_000.0, by: 250.0) {
            let rgb = SunriseCurve.rgb(kelvin: kelvin)
            for channel in [rgb.red, rgb.green, rgb.blue] {
                #expect(channel >= 0 && channel <= 255, "\(channel) at \(kelvin) K")
            }
        }
    }

    @Test("the first frame is black at 1800K and the last is full white-orange at 5500K")
    func frameEnds() {
        let first = SunriseCurve.frame(at: 0)
        #expect(first.brightness == 0)
        #expect(first.kelvin == 1800)
        #expect(first.washOpacity == 0)
        #expect(first.controlOpacity == 0.40)

        let last = SunriseCurve.frame(at: 1)
        #expect(last.brightness == 1)
        #expect(last.kelvin == 5500)
        #expect(last.washOpacity == 1)
        #expect(abs(last.controlOpacity - 0.90) < 1e-12)
        #expect(abs(last.color.green - 237.5) < 1)
    }

    @Test("the wash shows its color well before the brightness is high: min(1, eased x 6)")
    func washAmplitude() {
        for p in stride(from: 0.0, through: 1.0, by: 0.05) {
            let expected = min(1, SunriseCurve.eased(p) * 6)
            #expect(SunriseCurve.washAmplitude(p) == expected)
            #expect(SunriseCurve.frame(at: p).washOpacity == expected)
        }
        // At about 55 percent of the window the wash is already at full strength.
        #expect(SunriseCurve.washAmplitude(0.56) == 1)
        #expect(SunriseCurve.washAmplitude(0.2) < 0.1)
    }

    @Test("a frame bundles brightness, color and control opacity from one progress value")
    func frameInTheMiddle() {
        let frame = SunriseCurve.frame(at: 0.5)
        #expect(frame.brightness == SunriseCurve.eased(0.5))
        #expect(frame.kelvin == SunriseCurve.kelvin(at: 0.5))
        #expect(frame.color == SunriseCurve.rgb(kelvin: frame.kelvin))
        #expect(abs(frame.controlOpacity - 0.65) < 1e-12)
        // Out of range progress clamps like the curve.
        #expect(SunriseCurve.frame(at: 2) == SunriseCurve.frame(at: 1))
        #expect(SunriseCurve.frame(at: -1) == SunriseCurve.frame(at: 0))
    }
}

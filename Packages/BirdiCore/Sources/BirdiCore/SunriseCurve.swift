import Foundation

/// A color as three channels, each 0...255.
public struct SunriseRGB: Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

/// Everything the screen and the lights need for one moment of the sunrise.
public struct SunriseFrame: Equatable, Sendable {
    /// 0...1, the hardware screen brightness and the light brightness.
    public var brightness: Double
    public var kelvin: Double
    /// The full-strength color at `kelvin`, 0...255 per channel.
    public var color: SunriseRGB
    /// How strongly the wash is drawn over black, 0...1.
    public var washOpacity: Double
    /// How strongly the revealed controls show, 0.40...0.90.
    public var controlOpacity: Double

    public init(brightness: Double, kelvin: Double, color: SunriseRGB, washOpacity: Double, controlOpacity: Double) {
        self.brightness = brightness
        self.kelvin = kelvin
        self.color = color
        self.washOpacity = washOpacity
        self.controlOpacity = controlOpacity
    }
}

/// The sunrise ramp as pure functions (D-01, D-02). Progress is 0 at the start of the window and 1 at the
/// alarm. The screen is one flat color, so there is no shape here, only brightness, temperature and color.
public enum SunriseCurve {
    public static let startKelvin = 1800.0
    public static let endKelvin = 5500.0

    /// Slow start, fast finish: a cubic ease-in. The input clamps to 0...1, the output is 0 at 0 and exactly 1
    /// at 1, and one third of the way in it is only about 3.7 percent, so the room stays dark for a while.
    public static func eased(_ progress: Double) -> Double {
        let t = clamp01(progress)
        return t * t * t
    }

    /// The color temperature at this progress, 1800 K rising to 5500 K along the same curve as the brightness.
    public static func kelvin(at progress: Double) -> Double {
        startKelvin + (endKelvin - startKelvin) * eased(progress)
    }

    /// Tanner Helland's blackbody approximation, valid from 1000 K to 40000 K. Each channel is 0...255.
    /// Values for this phase: 1800 K is (255, 126, 0), 4000 K is (255, 206, 166), 5500 K is (255, 237, 222).
    public static func rgb(kelvin: Double) -> SunriseRGB {
        let t = min(max(kelvin, 1000), 40000) / 100
        let red = t <= 66 ? 255 : 329.698727446 * pow(t - 60, -0.1332047592)
        let green =
            t <= 66
            ? 99.4708025861 * log(t) - 161.1195681661
            : 288.1221695283 * pow(t - 60, -0.0755148492)
        let blue = t >= 66 ? 255 : (t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307)
        return SunriseRGB(red: clamp255(red), green: clamp255(green), blue: clamp255(blue))
    }

    /// How strongly the color is drawn over black: `min(1, eased * 6)`. The color shows before the brightness
    /// gets high, and the very first frame is true black, so the screen continues seamlessly from the pure
    /// black Bedside screen. This is look tuning, not a locked rule (D-01 only locks "one flat color").
    public static func washAmplitude(_ progress: Double) -> Double {
        min(1, eased(progress) * 6)
    }

    /// Everything for one moment: brightness, temperature, color, wash strength and the opacity of the
    /// revealed controls (0.40 at the start to 0.90 at the alarm, so a dim room is never glared at, D-03).
    public static func frame(at progress: Double) -> SunriseFrame {
        let p = clamp01(progress)
        let kelvin = kelvin(at: p)
        return SunriseFrame(
            brightness: eased(p),
            kelvin: kelvin,
            color: rgb(kelvin: kelvin),
            washOpacity: washAmplitude(p),
            controlOpacity: 0.40 + 0.50 * p
        )
    }

    private static func clamp01(_ value: Double) -> Double {
        // NaN reads as the start, so a bad input can never light the screen.
        value.isNaN ? 0 : min(max(value, 0), 1)
    }

    private static func clamp255(_ value: Double) -> Double {
        min(max(value, 0), 255)
    }
}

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

/// The sunrise ramp as pure functions of progress (D-01, D-02). Progress is 0 at the start of the window and
/// 1 at the alarm.
public enum SunriseCurve {
    public static let startKelvin = 1800.0
    public static let endKelvin = 5500.0

    public static func eased(_ progress: Double) -> Double { 0 }

    public static func kelvin(at progress: Double) -> Double { 0 }

    public static func rgb(kelvin: Double) -> SunriseRGB { SunriseRGB(red: 0, green: 0, blue: 0) }

    public static func washAmplitude(_ progress: Double) -> Double { 0 }

    public static func frame(at progress: Double) -> SunriseFrame {
        SunriseFrame(brightness: 0, kelvin: 0, color: SunriseRGB(red: 0, green: 0, blue: 0), washOpacity: 0, controlOpacity: 0)
    }
}

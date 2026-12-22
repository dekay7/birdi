import BirdiCore
import BirdiShared
import Foundation

/// One light update: the brightness and color temperature the lights should be at right now.
struct LightCommand: Equatable {
    var brightness: Double
    var kelvin: Double
    var accessoryIDs: [UUID]
}

/// What one tick of the sunrise asks for. The session applies it and does no thinking of its own.
struct SunriseOutput: Equatable {
    /// The hardware screen brightness to apply, 0...1.
    var screenBrightness: Double?
    /// The wash to draw. Nil while waiting, or when the screen sunrise is off.
    var frame: SunriseFrame?
    /// A light update to send now, if one is due.
    var light: LightCommand?
}

/// Turns the time into what Bedside Mode shows (SUN-01): black while waiting, then the eased warm wash from the
/// window start until the alarm, then the full sunrise held until the ring takes over.
///
/// It keeps nothing but the light throttle, so `update(now:)` called late (a person who enters Bedside Mode ten
/// minutes into the window, or a tick that was delayed) lands on the right value with no catch-up (D-04).
@MainActor
final class SunriseEngine {
    let window: WakeWindow
    private let sunrise: SunriseConfig
    private var throttle = LightThrottle()

    init(window: WakeWindow, sunrise: SunriseConfig) {
        self.window = window
        self.sunrise = sunrise
    }

    func update(now: Date) -> SunriseOutput {
        let phase = window.phase(at: now)
        // With sunrise off, or before the window, nothing ramps: not the screen and not the lights.
        guard phase != .waiting, sunrise.isEnabled else {
            return SunriseOutput(screenBrightness: 0, frame: nil, light: nil)
        }
        let frame = SunriseCurve.frame(at: window.progress(at: now))

        // Lights: throttled, and independent of the screen sunrise setting (SUN-03, D-09).
        var command: LightCommand?
        if throttle.shouldSend(at: now, phase: phase) {
            command = LightCommand(
                brightness: frame.brightness, kelvin: frame.kelvin, accessoryIDs: sunrise.homeKitAccessoryIDs)
        }

        // Screen: the wash runs only when the screen sunrise is on. Otherwise the screen stays black with the dim
        // clock.
        guard sunrise.useScreenSunrise else {
            return SunriseOutput(screenBrightness: 0, frame: nil, light: command)
        }
        return SunriseOutput(screenBrightness: frame.brightness, frame: frame, light: command)
    }
}

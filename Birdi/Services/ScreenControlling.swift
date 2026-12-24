import Foundation
import UIKit

// The seam between Bedside Mode and the device screen (BED-02). Bedside Mode only ever talks to a
// `ScreenControlling`, so the whole enter and exit flow runs in CI against `FakeScreen` without a device.

/// The two device-wide settings Bedside Mode changes: screen brightness and auto-lock.
@MainActor
protocol ScreenControlling: AnyObject {
    /// The brightness of the screen Birdi is on, from 0 to 1, or nil when there is no foreground screen to
    /// read. Bedside Mode refuses to start without one, so it never saves a made-up value.
    var brightness: Double? { get }
    /// Remembers the foreground screen for later writes and returns its brightness. Nil, remembering nothing
    /// new, when there is none.
    func capture() -> Double?
    /// Writes to the captured screen, or to the foreground one when none was captured. True only when Birdi was
    /// in the foreground at the write: off the foreground iOS may drop it, so it cannot count as done.
    @discardableResult
    func setBrightness(_ value: Double) -> Bool
    /// True keeps the screen on. Bedside Mode turns it on at entry and puts it back at every exit.
    var isIdleTimerDisabled: Bool { get set }
}

/// The real screen. It reads the screen of the foreground-active window scene: iOS 26 deprecates the
/// app-wide main-screen accessor, and guard `no-uiscreen-main` keeps it out of Birdi. It keeps the screen it
/// captured, so a write can still be tried on it when no scene is in the foreground.
@MainActor
final class UIKitScreen: ScreenControlling {
    private var captured: UIScreen?

    private var foreground: UIScreen? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .screen
    }

    var brightness: Double? {
        foreground.map { Double($0.brightness) }
    }

    func capture() -> Double? {
        guard let screen = foreground else { return nil }
        captured = screen
        return Double(screen.brightness)
    }

    @discardableResult
    func setBrightness(_ value: Double) -> Bool {
        let current = foreground
        (captured ?? current)?.brightness = CGFloat(value)
        return current != nil
    }

    var isIdleTimerDisabled: Bool {
        get { UIApplication.shared.isIdleTimerDisabled }
        set { UIApplication.shared.isIdleTimerDisabled = newValue }
    }
}

/// In-memory screen used by tests and previews. It records every brightness it was given, and like the real
/// screen it can only be read and written while Birdi is in the foreground.
@MainActor
final class FakeScreen: ScreenControlling {
    /// What the panel shows, whether or not Birdi can reach it.
    var deviceBrightness: Double
    /// False plays Birdi off the foreground: nothing to read, and a write does not reach the panel.
    var isForeground = true
    var isIdleTimerDisabled = false
    /// True plays iOS taking a write while Birdi is visible but not active: off the foreground the write reaches
    /// the panel, and it still is not reported as made in the foreground. Only a device shows whether iOS does.
    var takesInactiveWrites = false
    private(set) var setCalls: [Double] = []

    /// The panel's value in the foreground, nil otherwise. Setting a value plays the person choosing it with
    /// Birdi in the foreground, and setting nil takes Birdi off the foreground.
    var brightness: Double? {
        get { isForeground ? deviceBrightness : nil }
        set {
            if let newValue {
                deviceBrightness = newValue
                isForeground = true
            } else {
                isForeground = false
            }
        }
    }

    init(brightness: Double? = 0.5) {
        deviceBrightness = brightness ?? 0.5
        isForeground = brightness != nil
    }

    func capture() -> Double? {
        brightness
    }

    @discardableResult
    func setBrightness(_ value: Double) -> Bool {
        setCalls.append(value)
        if isForeground || takesInactiveWrites {
            deviceBrightness = value
        }
        return isForeground
    }

    // MARK: Test controls
    // `deviceBrightness`, `isForeground`, `brightness`, `takesInactiveWrites` and `isIdleTimerDisabled` are
    // settable above, so a test can leave Birdi, change the brightness as the person would, and read what Bedside
    // Mode did through `setCalls`.
}

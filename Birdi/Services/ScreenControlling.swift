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
    func setBrightness(_ value: Double)
    /// True keeps the screen on. Bedside Mode turns it on at entry and puts it back at every exit.
    var isIdleTimerDisabled: Bool { get set }
}

/// The real screen. It reads the screen of the foreground-active window scene: iOS 26 deprecates the
/// app-wide main-screen accessor, and guard `no-uiscreen-main` keeps it out of Birdi.
@MainActor
final class UIKitScreen: ScreenControlling {
    private var screen: UIScreen? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .screen
    }

    var brightness: Double? {
        screen.map { Double($0.brightness) }
    }

    func setBrightness(_ value: Double) {
        screen?.brightness = CGFloat(value)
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

    func setBrightness(_ value: Double) {
        setCalls.append(value)
        guard isForeground else { return }
        deviceBrightness = value
    }

    // MARK: Test controls
    // `deviceBrightness`, `isForeground`, `brightness` and `isIdleTimerDisabled` are settable above, so a test
    // can leave Birdi, change the brightness as the person would, and read what Bedside Mode did through
    // `setCalls`.
}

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

/// In-memory screen used by tests and previews. It records every brightness it was given.
@MainActor
final class FakeScreen: ScreenControlling {
    var brightness: Double?
    var isIdleTimerDisabled = false
    private(set) var setCalls: [Double] = []

    init(brightness: Double? = 0.5) {
        self.brightness = brightness
    }

    func setBrightness(_ value: Double) {
        setCalls.append(value)
        brightness = value
    }

    // MARK: Test controls
    // `brightness` and `isIdleTimerDisabled` are settable above, so a test can play "no foreground screen"
    // (nil) or a brightness the user chose, and read what Bedside Mode did through `setCalls`.
}

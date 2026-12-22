import BirdiCore
import UIKit

// The seam between Bedside Mode and the battery (BED-03). Bedside Mode only ever talks to a
// `BatteryMonitoring`, so the whole low battery flow runs in CI against `FakeBattery` without a device.

/// The device's battery. A reading means something only between `start()` and `stop()`.
@MainActor
protocol BatteryMonitoring: AnyObject {
    func start()
    func stop()
    func read() -> BatteryReading
}

/// The real battery. With monitoring off, iOS reports an unknown state and a level of -1.
@MainActor
final class UIDeviceBattery: BatteryMonitoring {
    func start() {
        UIDevice.current.isBatteryMonitoringEnabled = true
    }

    func stop() {
        UIDevice.current.isBatteryMonitoringEnabled = false
    }

    func read() -> BatteryReading {
        let device = UIDevice.current
        let state: BatteryChargeState =
            switch device.batteryState {
            case .unplugged: .unplugged
            case .charging: .charging
            case .full: .full
            default: .unknown
            }
        return BatteryReading(level: device.batteryLevel, state: state)
    }
}

/// In-memory battery used by tests and previews. Like the real one it tells nothing while monitoring is off,
/// so a read that forgot `start()` shows up in a test.
@MainActor
final class FakeBattery: BatteryMonitoring {
    /// What `read()` reports while monitoring is on.
    var reading: BatteryReading
    private(set) var isMonitoring = false

    nonisolated init(reading: BatteryReading = .unknown) {
        self.reading = reading
    }

    func start() {
        isMonitoring = true
    }

    func stop() {
        isMonitoring = false
    }

    func read() -> BatteryReading {
        isMonitoring ? reading : .unknown
    }
}

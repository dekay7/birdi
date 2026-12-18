import Foundation
import Observation

/// Settings that belong to this device only (SET-01, DEC-12). They live in UserDefaults and never sync.
@MainActor
@Observable
final class DeviceSettings {
    static let ringAlarmsKey = "birdi.ringAlarmsOnThisDevice"

    @ObservationIgnored private let defaults: UserDefaults
    private var storedRingAlarms: Bool

    /// `isPad` picks the default: an iPad stays quiet unless the user turns it on, an iPhone rings.
    /// A value the user has stored always wins over that default.
    init(defaults: UserDefaults, isPad: Bool) {
        self.defaults = defaults
        if let stored = defaults.object(forKey: "birdi.ringAlarmsOnThisDevice") as? Bool {
            storedRingAlarms = stored
        } else {
            storedRingAlarms = !isPad
        }
    }

    /// "Ring Alarms on This Device". Turning it off cancels this device's AlarmKit alarms on the next
    /// resync; it never touches the alarms themselves.
    var ringAlarmsOnThisDevice: Bool {
        get { storedRingAlarms }
        set {
            // Writing the current value again changes nothing, so nothing is stored and nothing is observed.
            guard newValue != storedRingAlarms else { return }
            storedRingAlarms = newValue
            defaults.set(newValue, forKey: DeviceSettings.ringAlarmsKey)
        }
    }
}

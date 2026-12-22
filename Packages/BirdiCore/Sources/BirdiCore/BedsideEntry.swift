import Foundation

// The battery rule of Bedside Mode, what Home says after Bedside Mode ended on its own, and the words for both
// (BED-03, D-07). The screen stays on all night, so a phone off power must stop before it runs flat.

/// Whether the device is on power, without UIKit.
public enum BatteryChargeState: Equatable, Sendable {
    case unknown
    case unplugged
    case charging
    case full
}

/// One battery reading. `level` runs 0 to 1 and is -1 when the device cannot tell.
public struct BatteryReading: Equatable, Sendable {
    public var level: Float
    public var state: BatteryChargeState

    public static let unknown = BatteryReading(level: -1, state: .unknown)

    public init(level: Float, state: BatteryChargeState) {
        self.level = level
        self.state = state
    }
}

/// When the battery is too low to keep the screen on. An unknown reading (a simulator, or monitoring off) counts
/// as plugged in, so it never ends Bedside Mode and never warns.
public enum BatteryGuard {
    /// Below this many percent, off power, Bedside Mode stops.
    public static let minimumPercent = 15

    /// The level as a rounded whole number of percent, or nil when unknown. Comparing whole numbers keeps
    /// exactly 15 percent from reading as below it. The product stays in `Float`: as a `Double`, 0.145 would
    /// come out just under 14.5 and round down.
    public static func percent(_ level: Float) -> Int? {
        guard level.isFinite, level >= 0 else { return nil }
        return Int((min(level, 1) * 100).rounded())
    }

    /// Off power with a known level.
    public static func isUnplugged(_ reading: BatteryReading) -> Bool {
        reading.state == .unplugged && percent(reading.level) != nil
    }

    /// Off power and below `minimumPercent`.
    public static func isLow(_ reading: BatteryReading) -> Bool {
        guard isUnplugged(reading), let percent = percent(reading.level) else { return false }
        return percent < minimumPercent
    }
}

public enum BedsideEntryGate: Equatable, Sendable {
    case refuseLowBattery
    case warnUnplugged
    case warnLowVolume
}

public enum BedsideEntry {
    public static func gates(
        battery: BatteryReading, outputVolume: Float, hasPreAlarmSound: Bool
    ) -> [BedsideEntryGate] { [] }
}

/// Why Home says Bedside Mode ended on its own. The raw value is what the app stores, so it survives a relaunch.
public enum BedsideNotice: String, Codable, Sendable {
    case pausedForBattery
    case alarmChanged
}

/// The words of the entry warnings and the Home notices (UI-SPEC copywriting contract). Plain English, no em
/// dashes.
public enum BedsideEntryText {
    public static let pausedMessage = "Bedside Mode paused to save battery. Your alarm is still set."
    public static let alarmChangedMessage = "Bedside Mode stopped because your alarm changed. Check your next alarm."
    public static let dismissNoticeTitle = "Dismiss Notice"

    public static let startTitle = ""
    public static let dontStartTitle = ""
    public static let closeAlertTitle = ""

    public static func title(for gate: BedsideEntryGate) -> String { "" }
    public static func message(for gate: BedsideEntryGate) -> String { "" }

    public static func message(for notice: BedsideNotice) -> String {
        switch notice {
        case .pausedForBattery: pausedMessage
        case .alarmChanged: alarmChangedMessage
        }
    }
}

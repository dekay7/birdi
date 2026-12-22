import Foundation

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

public enum BatteryGuard {
    public static let minimumPercent = 15

    public static func percent(_ level: Float) -> Int? { nil }
    public static func isLow(_ reading: BatteryReading) -> Bool { false }
    public static func isUnplugged(_ reading: BatteryReading) -> Bool { false }
}

public enum BedsideNotice: String, Codable, Sendable {
    case pausedForBattery
    case alarmChanged
}

public enum BedsideEntryText {
    public static let pausedMessage = ""
    public static let dismissNoticeTitle = ""

    public static func message(for notice: BedsideNotice) -> String { "" }
}

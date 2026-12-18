import Foundation

#if canImport(AlarmKit)
import AlarmKit
#endif

/// What an alarm carries to the Lock Screen (DATA-06). The app writes it when scheduling and the
/// widget extension reads it from `AlarmAttributes<BirdiAlarmMetadata>`. AlarmKit tells alarms apart by
/// alarm ID, so two alarms with the same label simply hold equal metadata.
public struct BirdiAlarmMetadata: Codable, Hashable, Sendable {
    public var label: String
    public var sunriseTime: Date?
    public var hasChallenge: Bool

    public init(label: String = "", sunriseTime: Date? = nil, hasChallenge: Bool = false) {
        self.label = label
        self.sunriseTime = sunriseTime
        self.hasChallenge = hasChallenge
    }

    private enum CodingKeys: String, CodingKey {
        case label, sunriseTime, hasChallenge
    }

    /// Every key is optional so older or partial payloads still decode; unknown keys are ignored.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        sunriseTime = try c.decodeIfPresent(Date.self, forKey: .sunriseTime)
        hasChallenge = try c.decodeIfPresent(Bool.self, forKey: .hasChallenge) ?? false
    }
}

// AlarmKit does not exist on watchOS or macOS.
#if canImport(AlarmKit)
extension BirdiAlarmMetadata: AlarmMetadata {}
#endif

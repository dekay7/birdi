import Foundation

/// The seam between the alarm engine and smart lights (DATA-05, DEC-07).
///
/// Phase 5 adds a HomeKit implementation behind this protocol. No Phase 1 code calls it on the
/// alarm path, and this file imports no framework, so the alarm never depends on HomeKit.
public protocol LightControlService: Sendable {
    /// Whether a light backend is connected and usable.
    func isAvailable() async -> Bool
    /// Starts a sunrise ramp lasting `duration` seconds on the given accessories.
    func beginSunrise(duration: TimeInterval, accessoryIDs: [UUID]) async throws
    /// Stops a running sunrise ramp.
    func cancelSunrise() async
}

/// Used until Phase 5: reports itself unavailable and does nothing.
public struct NoOpLightControlService: LightControlService {
    public init() {}

    public func isAvailable() async -> Bool {
        false
    }

    public func beginSunrise(duration: TimeInterval, accessoryIDs: [UUID]) async throws {}

    public func cancelSunrise() async {}
}

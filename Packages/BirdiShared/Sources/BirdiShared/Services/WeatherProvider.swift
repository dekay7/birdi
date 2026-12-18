import Foundation

/// A weather reading the morning briefing can show.
public struct WeatherSnapshot: Codable, Hashable, Sendable {
    public var summary: String
    public var temperatureCelsius: Double
    /// SF Symbols name for the conditions.
    public var symbolName: String

    public init(summary: String, temperatureCelsius: Double, symbolName: String) {
        self.summary = summary
        self.temperatureCelsius = temperatureCelsius
        self.symbolName = symbolName
    }
}

/// The seam between the briefing and a weather source (DATA-05, DEC-07).
///
/// Phase 5 adds a WeatherKit implementation behind this protocol. No Phase 1 code calls it on
/// the alarm path, and this file imports no framework.
public protocol WeatherProvider: Sendable {
    /// Conditions around `date`, or `nil` when none are available.
    func currentConditions(at date: Date) async -> WeatherSnapshot?
}

/// Used until Phase 5: never has any conditions.
public struct NoOpWeatherProvider: WeatherProvider {
    public init() {}

    public func currentConditions(at date: Date) async -> WeatherSnapshot? {
        nil
    }
}

import Foundation
import Testing

@testable import BirdiShared

/// Compile-time proof that the protocols are the seam: this function accepts any implementation.
private func probe(
    light: some LightControlService,
    weather: some WeatherProvider
) async throws -> (available: Bool, snapshot: WeatherSnapshot?) {
    let available = await light.isAvailable()
    try await light.beginSunrise(duration: 1200, accessoryIDs: [UUID()])
    await light.cancelSunrise()
    let snapshot = await weather.currentConditions(at: Date(timeIntervalSince1970: 1_800_000_000))
    return (available, snapshot)
}

/// A light backend written before `apply` existed: it implements only the three original requirements.
private struct MinimalLight: LightControlService {
    func isAvailable() async -> Bool { true }
    func beginSunrise(duration: TimeInterval, accessoryIDs: [UUID]) async throws {}
    func cancelSunrise() async {}
}

@Suite("Service stubs")
struct ServiceStubTests {
    @Test("the no-op light service is unavailable and never throws")
    func noOpLight() async throws {
        let light = NoOpLightControlService()
        #expect(await light.isAvailable() == false)
        try await light.beginSunrise(duration: 600, accessoryIDs: [])
        try await light.beginSunrise(duration: 0, accessoryIDs: [UUID(), UUID()])
        await light.cancelSunrise()
    }

    @Test("the no-op light service accepts one sunrise step and never throws")
    func noOpApply() async throws {
        let light = NoOpLightControlService()
        try await light.apply(brightness: 0.5, kelvin: 3000, accessoryIDs: [])
        try await light.apply(brightness: 0, kelvin: 1800, accessoryIDs: [UUID()])
        try await light.apply(brightness: 1, kelvin: 5500, accessoryIDs: [UUID(), UUID()])
    }

    @Test("a light service that does not implement apply still compiles, and the default does nothing")
    func applyHasADefault() async throws {
        let light = MinimalLight()
        try await light.apply(brightness: 0.5, kelvin: 3000, accessoryIDs: [UUID()])
        #expect(await light.isAvailable())
    }

    @Test("the no-op weather provider returns nil")
    func noOpWeather() async {
        let weather = NoOpWeatherProvider()
        #expect(await weather.currentConditions(at: Date(timeIntervalSince1970: 0)) == nil)
        #expect(await weather.currentConditions(at: .now) == nil)
    }

    @Test("the no-op types plug into code written against the protocols")
    func protocolsAreTheSeam() async throws {
        let result = try await probe(light: NoOpLightControlService(), weather: NoOpWeatherProvider())
        #expect(result.available == false)
        #expect(result.snapshot == nil)
    }

    @Test("WeatherSnapshot round-trips through JSON")
    func snapshotRoundTrip() throws {
        let original = WeatherSnapshot(summary: "Clear", temperatureCelsius: 11.5, symbolName: "sun.max")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(WeatherSnapshot.self, from: data)
        #expect(decoded == original)
    }
}

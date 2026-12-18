import Foundation
import Testing

@testable import BirdiShared

@Suite("BirdiAlarmMetadata")
struct BirdiAlarmMetadataTests {
    @Test("empty JSON object decodes to the defaults")
    func emptyObjectDecodesToDefaults() throws {
        let value = try JSONDecoder().decode(BirdiAlarmMetadata.self, from: Data("{}".utf8))
        #expect(value.label == "")
        #expect(value.sunriseTime == nil)
        #expect(value.hasChallenge == false)
    }

    @Test("an extra key is ignored")
    func extraKeyIsIgnored() throws {
        let json = #"{"label":"Gym","hasChallenge":true,"futureField":42}"#
        let value = try JSONDecoder().decode(BirdiAlarmMetadata.self, from: Data(json.utf8))
        #expect(value.label == "Gym")
        #expect(value.hasChallenge == true)
        #expect(value.sunriseTime == nil)
    }

    @Test("emoji, accents and non-Latin scripts round-trip unchanged")
    func unicodeLabelRoundTrips() throws {
        let original = BirdiAlarmMetadata(
            label: "Gym 🏋️ café 早上",
            sunriseTime: Date(timeIntervalSince1970: 1_800_000_000),
            hasChallenge: true
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(BirdiAlarmMetadata.self, from: data)
        #expect(decoded == original)
        #expect(decoded.label == "Gym 🏋️ café 早上")
    }

    @Test("two alarms with the same label hold equal, equally hashed metadata")
    func sameLabelIsEqualAndHashesEqual() {
        let a = BirdiAlarmMetadata(label: "Work")
        let b = BirdiAlarmMetadata(label: "Work")
        #expect(a == b)
        #expect(a.hashValue == b.hashValue)
        #expect(Set([a, b]).count == 1)
    }
}

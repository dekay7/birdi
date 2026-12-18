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
}

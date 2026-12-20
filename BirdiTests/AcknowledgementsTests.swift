import BirdiCore
import XCTest

@testable import Birdi

/// The Acknowledgements screen lists what the bundled `sounds.json` says (SET-03, D-21). The screen reads
/// `services.catalog` through `SoundCredits.sections(from:)`, so this test runs the same path on the real
/// bundled manifest.
@MainActor
final class AcknowledgementsTests: XCTestCase {
    func testTheBundledManifestCreditsTheFourTonesAndNoSpikes() {
        let catalog = AppServices.bundledCatalog()
        let sections = SoundCredits.sections(from: catalog)

        let tones = sections.first { $0.title == "Alarm tones" }
        XCTAssertNotNil(tones, "the bundled manifest has tones, so the Alarm tones section is drawn")
        let toneIDs = Set(tones?.credits.map(\.id) ?? [])
        for id in ["crisp_chime", "bright_birdsong", "soft_bell", "rising_tone"] {
            XCTAssertTrue(toneIDs.contains(id), "\(id) is in sounds.json, so it must be credited")
        }

        let allIDs = sections.flatMap(\.credits).map(\.id)
        XCTAssertFalse(allIDs.contains { $0.hasPrefix("spike_") }, "spike entries are never credited")
    }

    func testEveryBundledCreditHasAnAuthorAndALicenseName() {
        let credits = SoundCredits.sections(from: AppServices.bundledCatalog()).flatMap(\.credits)
        XCTAssertFalse(credits.isEmpty)
        for credit in credits {
            XCTAssertFalse(credit.author.isEmpty, "\(credit.id) has no author")
            XCTAssertFalse(credit.licenseName.isEmpty, "\(credit.id) has no license")
        }
    }
}

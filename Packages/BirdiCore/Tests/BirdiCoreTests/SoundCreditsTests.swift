import Foundation
import Testing
@testable import BirdiCore

// Acknowledgements are generated from the manifest (D-21, SET-03). Fixtures are inline because the podman
// test container only mounts the BirdiCore package.

private func entry(_ id: String, _ kind: SoundKind, source: String = "generated:scripts/generate_tones.py") -> SoundEntry {
    SoundEntry(
        id: id,
        file: "\(id).caf",
        kind: kind,
        title: id.replacingOccurrences(of: "_", with: " ").capitalized,
        author: "Birdi project (generated)",
        sourceURL: source,
        license: "CC0-1.0"
    )
}

@Suite("Sound credits (SET-03)")
struct SoundCreditsTests {
    @Test("loops come first under Pre-alarm sounds, then tones under Alarm tones, spikes never")
    func sectionsListLoopsThenTonesAndDropSpikes() {
        let catalog = SoundCatalog(
            schemaVersion: 1,
            sounds: [
                entry("crisp_chime", .tone),
                entry("spike_be_20s", .spike),
                entry("gentle_birds", .loop),
                entry("soft_bell", .tone),
            ]
        )
        let sections = SoundCredits.sections(from: catalog)
        #expect(sections.map(\.title) == ["Pre-alarm sounds", "Alarm tones"])
        #expect(sections.first?.credits.map(\.id) == ["gentle_birds"])
        #expect(sections.last?.credits.map(\.id) == ["crisp_chime", "soft_bell"])
        #expect(sections.flatMap(\.credits).allSatisfy { !$0.id.hasPrefix("spike_") })
    }

    @Test("a catalog with only tones has one section and the empty catalog has none")
    func emptySectionsAreNotDrawn() {
        let tonesOnly = SoundCatalog(schemaVersion: 1, sounds: [entry("crisp_chime", .tone), entry("spike_a", .spike)])
        #expect(SoundCredits.sections(from: tonesOnly).map(\.title) == ["Alarm tones"])
        #expect(SoundCredits.sections(from: .empty).isEmpty)
        let spikesOnly = SoundCatalog(schemaVersion: 1, sounds: [entry("spike_a", .spike)])
        #expect(SoundCredits.sections(from: spikesOnly).isEmpty)
    }

    @Test("the three allowed license ids show their readable names and unknown ids show as written")
    func licenseNames() {
        #expect(SoundCredits.licenseName("CC0-1.0") == "CC0 1.0 (public domain)")
        #expect(SoundCredits.licenseName("CC-BY-4.0") == "CC BY 4.0")
        #expect(SoundCredits.licenseName("CC-BY-3.0") == "CC BY 3.0")
        #expect(SoundCredits.licenseName("MIT") == "MIT")
    }

    @Test("only an https source with a host becomes a link")
    func onlyHTTPSBecomesALink() throws {
        let link = SoundCredits.source("https://freesound.org/s/1/")
        #expect(link == .link(try #require(URL(string: "https://freesound.org/s/1/"))))
        #expect(SoundCredits.source("generated:scripts/generate_tones.py") == .text("Generated for Birdi"))
        #expect(SoundCredits.source("http://example.com") == .text("http://example.com"))
        #expect(SoundCredits.source("javascript:alert(1)") == .text("javascript:alert(1)"))
        #expect(SoundCredits.source("https://") == .text("https://"))
        #expect(SoundCredits.source("") == .text(""))
    }

    @Test("a credit carries the manifest's title, author, license name and source")
    func creditFields() throws {
        let catalog = SoundCatalog(schemaVersion: 1, sounds: [entry("crisp_chime", .tone)])
        let credit = try #require(SoundCredits.sections(from: catalog).first?.credits.first)
        #expect(credit.title == "Crisp Chime")
        #expect(credit.author == "Birdi project (generated)")
        #expect(credit.licenseName == "CC0 1.0 (public domain)")
        #expect(credit.source == .text("Generated for Birdi"))
    }

    @Test("the fixed words match the copy contract")
    func fixedWords() {
        #expect(SoundCredits.loopsHeader == "Pre-alarm sounds")
        #expect(SoundCredits.tonesHeader == "Alarm tones")
        #expect(SoundCredits.footer == "Sounds were trimmed, looped and converted for Birdi.")
        #expect(SoundCredits.emptyTitle == "No credits to show")
        #expect(SoundCredits.emptyMessage == "Birdi could not read its sound list. Close and reopen Birdi.")
    }
}

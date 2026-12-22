import Foundation
import Testing
@testable import BirdiCore

// The podman test container only mounts the BirdiCore package, so fixtures are inline.

private let manifestJSON = """
{
  "schemaVersion": 1,
  "sounds": [
    {"id": "crisp_chime", "file": "crisp_chime.caf", "kind": "tone", "title": "Crisp Chime",
     "author": "Birdi project (generated)", "sourceURL": "generated:scripts/generate_tones.py", "license": "CC0-1.0"},
    {"id": "soft_bell", "file": "soft_bell.caf", "kind": "tone", "title": "Soft Bell",
     "author": "Birdi project (generated)", "sourceURL": "generated:scripts/generate_tones.py", "license": "CC0-1.0"}
  ]
}
"""

private func catalog(_ json: String) throws -> SoundCatalog {
    try SoundCatalog.decode(Data(json.utf8))
}

@Suite("Sound catalog (FND-04)")
struct SoundCatalogTests {
    @Test func decodesTwoTonesInManifestOrder() throws {
        let catalog = try catalog(manifestJSON)
        #expect(catalog.schemaVersion == 1)
        #expect(catalog.sounds.count == 2)
        #expect(catalog.tones.map(\.id) == ["crisp_chime", "soft_bell"])
        #expect(catalog.tones.allSatisfy { $0.kind == .tone })
        let first = try #require(catalog.entry(id: "crisp_chime"))
        #expect(first.title == "Crisp Chime")
        #expect(first.license == "CC0-1.0")
        #expect(first.sourceURL == "generated:scripts/generate_tones.py")
    }

    @Test func toneFileNameComesFromTheManifest() throws {
        let catalog = try catalog(manifestJSON)
        #expect(catalog.alarmToneFileName(for: "soft_bell") == "soft_bell.caf")
        #expect(catalog.alarmToneFileName(for: "crisp_chime") == "crisp_chime.caf")
    }

    @Test func unknownToneIDHasNoFileName() throws {
        let catalog = try catalog(manifestJSON)
        #expect(catalog.alarmToneFileName(for: "nope") == nil)
        #expect(catalog.alarmToneFileName(for: "") == nil)
        #expect(SoundCatalog.empty.alarmToneFileName(for: "crisp_chime") == nil)
    }

    @Test func loopEntryHasNoAlarmToneFileName() throws {
        let json = """
        {"schemaVersion": 1, "sounds": [
          {"id": "gentle_birds", "file": "gentle_birds.m4a", "kind": "loop", "title": "Gentle Birds"}
        ]}
        """
        let catalog = try catalog(json)
        #expect(catalog.entry(id: "gentle_birds") != nil)
        #expect(catalog.alarmToneFileName(for: "gentle_birds") == nil)
        #expect(catalog.tones.isEmpty)
    }

    @Test func spikeEntryResolvesButIsNotListedAsATone() throws {
        let json = """
        {"schemaVersion": 1, "sounds": [
          {"id": "spike_little_endian", "file": "spike_le.caf", "kind": "spike", "title": "Spike LE"}
        ]}
        """
        let catalog = try catalog(json)
        #expect(catalog.alarmToneFileName(for: "spike_little_endian") == "spike_le.caf")
        #expect(catalog.tones.isEmpty)
    }

    /// Invariant from the assumption-delta decision: a tone cannot bypass the manifest.
    @Test func everyToneEntryResolvesThroughTheManifest() throws {
        let catalog = try catalog(manifestJSON)
        for tone in catalog.tones {
            #expect(catalog.alarmToneFileName(for: tone.id) == tone.file)
        }
    }

    @Test func unknownKindIsDroppedAndTheRestStillDecode() throws {
        let json = """
        {"schemaVersion": 1, "sounds": [
          {"id": "a", "file": "a.caf", "kind": "tone", "title": "A"},
          {"id": "b", "file": "b.caf", "kind": "hologram", "title": "B"},
          {"id": "c", "file": "c.caf", "kind": "tone", "title": "C"}
        ]}
        """
        let catalog = try catalog(json)
        #expect(catalog.sounds.map(\.id) == ["a", "c"])
        #expect(catalog.entry(id: "b") == nil)
    }

    @Test func entryMissingRequiredFieldsIsDropped() throws {
        let json = """
        {"schemaVersion": 1, "sounds": [
          {"file": "x.caf", "kind": "tone", "title": "No id"},
          {"id": "ok", "file": "ok.caf", "kind": "tone", "title": "Ok"}
        ]}
        """
        let catalog = try catalog(json)
        #expect(catalog.sounds.map(\.id) == ["ok"])
        #expect(catalog.sounds.first?.author == "")
    }

    @Test func fileNameWithPathComponentsIsRejected() throws {
        let json = """
        {"schemaVersion": 1, "sounds": [
          {"id": "evil", "file": "../secret.caf", "kind": "tone", "title": "Evil"}
        ]}
        """
        let catalog = try catalog(json)
        #expect(catalog.alarmToneFileName(for: "evil") == nil)
    }

    @Test func loopFileNameComesFromTheManifest() throws {
        let json = """
        {"schemaVersion": 1, "sounds": [
          {"id": "gentle_birds", "file": "gentle_birds.m4a", "kind": "loop", "title": "Gentle Birds"}
        ]}
        """
        let catalog = try catalog(json)
        #expect(catalog.loopFileName(for: "gentle_birds") == "gentle_birds.m4a")
    }

    @Test func onlyALoopHasALoopFileName() throws {
        let catalog = try catalog(manifestJSON)
        #expect(catalog.loopFileName(for: "crisp_chime") == nil)
        #expect(catalog.loopFileName(for: "nope") == nil)
        #expect(SoundCatalog.empty.loopFileName(for: "gentle_birds") == nil)
    }

    @Test func loopFileNameWithPathComponentsIsRejected() throws {
        let json = """
        {"schemaVersion": 1, "sounds": [
          {"id": "evil", "file": "../secret.m4a", "kind": "loop", "title": "Evil"},
          {"id": "blank", "file": "", "kind": "loop", "title": "Blank"}
        ]}
        """
        let catalog = try catalog(json)
        #expect(catalog.loopFileName(for: "evil") == nil)
        #expect(catalog.loopFileName(for: "blank") == nil)
    }

    @Test func malformedJSONThrows() {
        #expect(throws: (any Error).self) { try SoundCatalog.decode(Data("{ not json".utf8)) }
        #expect(throws: (any Error).self) { try SoundCatalog.decode(Data("[]".utf8)) }
        #expect(throws: (any Error).self) { try SoundCatalog.decode(Data()) }
    }

    @Test func emptyCatalogHasNoSounds() {
        #expect(SoundCatalog.empty.sounds.isEmpty)
        #expect(SoundCatalog.empty.tones.isEmpty)
        #expect(SoundCatalog.empty.entry(id: "crisp_chime") == nil)
    }

    // MARK: Pre-alarm loops (DEC-05)

    @Test func preAlarmLoopIDsAreTheFiveShippedIDsInOrder() {
        #expect(
            PreAlarmLoop.ids == [
                "gentle_birds", "soft_rain", "ocean_waves", "forest_stream", "morning_forest",
            ])
    }

    @Test func preAlarmLoopTitlesAreTitleCased() {
        #expect(PreAlarmLoop.title(for: "morning_forest") == "Morning Forest")
        #expect(PreAlarmLoop.title(for: "gentle_birds") == "Gentle Birds")
        #expect(PreAlarmLoop.title(for: "soft_rain") == "Soft Rain")
        #expect(PreAlarmLoop.title(for: "rain") == "Rain")
        #expect(PreAlarmLoop.ids.map(PreAlarmLoop.title(for:)).allSatisfy { !$0.isEmpty && !$0.contains("_") })
    }
}

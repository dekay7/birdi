import Foundation
import Testing
@testable import BirdiCore

@Suite("Heavy Sleeper config rules (HS-01, D-11)")
struct HeavySleeperConfigTests {
    // MARK: Counts

    @Test func countOptionsAreTheFourChoicesWithFiftyAsTheDefault() {
        #expect(HeavySleeperConfig.countOptions == [25, 50, 100, 200])
        #expect(HeavySleeperConfig().targetCount == 50)
    }

    @Test func nearestCountSnapsToAnOption() {
        for value in [Int.min, -4, 0, 24, 25, 37] {
            #expect(HeavySleeperConfig.nearestCount(value) == 25, "\(value)")
        }
        #expect(HeavySleeperConfig.nearestCount(38) == 50)
        for value in [151, 200, 201, 1000, Int.max] {
            #expect(HeavySleeperConfig.nearestCount(value) == 200, "\(value)")
        }
    }

    @Test func aCountHalfwayBetweenTwoOptionsTakesTheLowerOne() {
        #expect(HeavySleeperConfig.nearestCount(75) == 50)
        #expect(HeavySleeperConfig.nearestCount(76) == 100)
        #expect(HeavySleeperConfig.nearestCount(150) == 100)
        #expect(HeavySleeperConfig.nearestCount(151) == 200)
    }

    // MARK: Phrase

    private func normalizedPhrase(_ phrase: String) -> String {
        HeavySleeperConfig(mantraPhrase: phrase).normalized().mantraPhrase
    }

    @Test func wordCountIgnoresPartsWithoutALetterOrDigit() {
        #expect(HeavySleeperConfig.wordCount("one two three") == 3)
        #expect(HeavySleeperConfig.wordCount("  wake \n up  - ! 7 ") == 3)
        #expect(HeavySleeperConfig.wordCount("... !!") == 0)
    }

    @Test func aPhraseOfThreeWordsStaysAndIsTrimmed() {
        #expect(normalizedPhrase("  one two three \n") == "one two three")
    }

    @Test func aPhraseOfTwoWordsBecomesTheDefaultPhrase() {
        #expect(HeavySleeperConfig.defaultPhrase == "I am awake and ready for the day")
        #expect(HeavySleeperConfig().mantraPhrase == HeavySleeperConfig.defaultPhrase)
        #expect(normalizedPhrase("wake up") == HeavySleeperConfig.defaultPhrase)
        #expect(normalizedPhrase("") == HeavySleeperConfig.defaultPhrase)
    }

    @Test func aPhraseKeepsAtMostOneHundredCharacters() {
        #expect(HeavySleeperConfig.maxPhraseLength == 100)
        let exact = "one two " + String(repeating: "a", count: 92)
        #expect(exact.count == 100)
        #expect(normalizedPhrase(exact) == exact)
        #expect(normalizedPhrase(exact + "b") == exact)
    }

    // MARK: Idempotence

    @Test func normalizingTwiceGivesTheSameConfigAsOnce() {
        // The cut at 100 Characters lands on a space, which must not survive into a second pass.
        let phrase = "one two " + String(repeating: "a", count: 91) + " tail"
        let config = HeavySleeperConfig(targetCount: 75, mantraPhrase: phrase)
        let once = config.normalized()
        #expect(once.targetCount == 50)
        #expect(once.mantraPhrase == "one two " + String(repeating: "a", count: 91))
        #expect(once.normalized() == once)
    }

    @Test func theDecoderKeepsStoredValuesAsTheyAre() throws {
        let json = #"{"targetCount": 80, "mantraPhrase": "Up"}"#
        let config = try JSONDecoder().decode(HeavySleeperConfig.self, from: Data(json.utf8))
        #expect(config.targetCount == 80)
        #expect(config.mantraPhrase == "Up")
    }

    // MARK: Photo Hunt objects (HS-06, D-10)

    private let defaults = ["mug", "shoe", "chair", "sink", "refrigerator"]

    private func object(_ id: String) throws -> PhotoObject {
        try #require(PhotoObjectCatalog.object(id: id))
    }

    @Test func theCatalogHoldsSixteenObjectsWithUniqueIDsAndLabels() {
        #expect(PhotoObjectCatalog.all.count == 16)
        #expect(PhotoObjectCatalog.all.map(\.id) == [
            "mug", "shoe", "chair", "sink", "refrigerator", "microwave", "toaster", "kettle",
            "stove", "toilet", "washer", "trash_can", "television", "plant", "backpack", "umbrella",
        ])
        let labels = PhotoObjectCatalog.all.flatMap(\.labels)
        #expect(Set(labels).count == labels.count)
        #expect(PhotoObjectCatalog.all.allSatisfy { !$0.labels.isEmpty })
    }

    @Test func theLabelsAreTheClassifiersIdentifiers() {
        #expect(PhotoObjectCatalog.all.map(\.labels) == [
            ["mug", "cup"], ["shoes", "sneaker", "footwear", "sandal"],
            ["chair", "chair_other", "folding_chair", "swivel_chair", "armchair"],
            ["kitchen_sink", "kitchen_faucet", "bathroom_faucet"], ["refrigerator"], ["microwave"],
            ["toaster", "toaster_oven"], ["kettle", "teapot"], ["stove", "oven", "kitchen_oven"], ["toilet_seat"],
            ["laundry_machine"], ["trash_can"], ["television"], ["plant", "decorative_plant"], ["backpack"],
            ["umbrella"],
        ])
    }

    @Test func everyObjectHasANameAndASentenceName() {
        #expect(PhotoObjectCatalog.all.map(\.name) == [
            "Mug or cup", "Shoe", "Chair", "Sink or faucet", "Refrigerator", "Microwave", "Toaster",
            "Kettle or teapot", "Stove or oven", "Toilet", "Washing machine", "Trash can", "TV", "Plant",
            "Backpack", "Umbrella",
        ])
        #expect(PhotoObjectCatalog.all.map(\.sentenceName) == [
            "a mug or cup", "a shoe", "a chair", "a sink or faucet", "a refrigerator", "a microwave", "a toaster",
            "a kettle or teapot", "a stove or oven", "a toilet", "a washing machine", "a trash can", "a TV",
            "a plant", "a backpack", "an umbrella",
        ])
    }

    @Test func theFiveDefaultsAreThePreselectedObjects() {
        #expect(PhotoObjectCatalog.defaultIDs == defaults)
        #expect(PhotoObjectCatalog.all.filter(\.isDefault).map(\.id) == defaults)
        #expect(HeavySleeperConfig().photoTargetObjects == defaults)
    }

    @Test func oldStoredNamesMapOntoTheCatalog() {
        #expect(PhotoObjectCatalog.migrated(["coffee mug", "toothbrush", "shoe", "chair", "sink"]) == defaults)
    }

    @Test func anEmptyOrUnknownListBecomesTheDefaults() {
        #expect(PhotoObjectCatalog.migrated([]) == defaults)
        #expect(PhotoObjectCatalog.migrated(["laser"]) == defaults)
    }

    @Test func aListIsInCatalogOrderWithoutDuplicates() {
        #expect(PhotoObjectCatalog.migrated(["umbrella", "mug", "mug"]) == ["mug", "umbrella"])
        #expect(PhotoObjectCatalog.migrated(["coffee mug", "mug"]) == ["mug"])
    }

    @Test func normalizedMigratesTheObjects() {
        let once = HeavySleeperConfig(photoTargetObjects: ["umbrella", "coffee mug", "laser"]).normalized()
        #expect(once.photoTargetObjects == ["mug", "umbrella"])
        #expect(once.normalized() == once)
    }

    @Test func pickIsRepeatableAndStaysInTheList() {
        let ids = ["chair", "umbrella"]
        var first = SeededGenerator(seed: 7)
        var second = SeededGenerator(seed: 7)
        var seen: Set<String> = []
        for _ in 0..<50 {
            let picked = PhotoObjectCatalog.pick(from: ids, using: &first)
            #expect(picked == PhotoObjectCatalog.pick(from: ids, using: &second))
            seen.insert(picked.id)
        }
        #expect(seen == Set(ids))
    }

    @Test func pickFromAnEmptyListUsesTheDefaults() {
        var generator = SeededGenerator(seed: 1)
        for _ in 0..<20 {
            #expect(defaults.contains(PhotoObjectCatalog.pick(from: [], using: &generator).id))
        }
    }

    @Test func aLabelMatchesOnlyByExactEquality() throws {
        let mug = try object("mug")
        #expect(PhotoObjectCatalog.matches(["cup", "table"], object: mug))
        #expect(!PhotoObjectCatalog.matches(["Cup"], object: mug))
        #expect(!PhotoObjectCatalog.matches(["cupboard", "mu"], object: mug))
        #expect(!PhotoObjectCatalog.matches([], object: mug))
        #expect(!PhotoObjectCatalog.matches(["chair"], object: mug))
    }

    @Test func aPhotoOfTwoObjectsCountsOnlyWithALabelOfTodaysObject() throws {
        let labels = ["chair", "shoes"]
        #expect(PhotoObjectCatalog.matches(labels, object: try object("chair")))
        #expect(PhotoObjectCatalog.matches(labels, object: try object("shoe")))
        #expect(!PhotoObjectCatalog.matches(labels, object: try object("mug")))
    }
}

/// SplitMix64, so that a pick can be repeated.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

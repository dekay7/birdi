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
}

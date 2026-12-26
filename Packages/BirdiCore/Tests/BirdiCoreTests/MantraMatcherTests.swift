import Foundation
import Testing
@testable import BirdiCore

@Suite("Mantra matching (HS-05, D-13, D-14)")
struct MantraMatcherTests {
    private let phrase = "I am awake and ready for the day"

    private let broadcast = [
        "the news at seven", "and that is the outlook for the day", "and for the rest of the day, rain",
        "I am joined now by the minister", "I am ready for the next question", "good morning and welcome to the show",
        "she was awake all day", "and now the weather for the weekend",
    ]

    /// Repeats completed by each text in turn.
    private func repeats(_ texts: [String], phrase: String? = nil) -> [Int] {
        var counter = MantraCounter(phrase: phrase ?? self.phrase)
        return texts.map { counter.addFinal($0) }
    }

    private func attempts(_ text: String, phrase: String? = nil) -> Int {
        MantraMatcher.attempts(in: text, phrase: phrase ?? self.phrase)
    }

    // MARK: Words

    @Test func wordsAreLowercasedAndStripped() {
        #expect(MantraMatcher.words("I'm UP, at 7!\n Go - now.") == ["i", "am", "up", "at", "7", "go", "now"])
        #expect(MantraMatcher.words("I\u{2019}m don't") == ["i", "am", "dont"])
        #expect(MantraMatcher.words("  ...  ") == [])
    }

    @Test func longerWordsMayBeOneLetterWrong() {
        #expect(MantraMatcher.isMatch("ready", "reedy"))
        #expect(MantraMatcher.isMatch("wake", "awake"))
        #expect(MantraMatcher.isMatch("awake", "awak"))
        #expect(MantraMatcher.isMatch("am", "am"))
        #expect(!MantraMatcher.isMatch("for", "far"))
        #expect(!MantraMatcher.isMatch("morning", "warning"))
        #expect(!MantraMatcher.isMatch("ready", "raedy"))
    }

    // MARK: Repeats

    @Test func smallSlipsStillCount() {
        #expect(repeats(["I'm awake and ready for the day"]) == [1])
        #expect(repeats(["I\u{2019}m awake and ready for the day"]) == [1])
        #expect(repeats(["I'm a wake and ready for a day"]) == [1])
    }

    @Test func partsUnrelatedSpeechAndReverseOrderCountNothing() {
        #expect(repeats(["awake ready day"]) == [0])
        #expect(repeats([""]) == [0])
        #expect(repeats(["please pass the salt and close the window before you leave"]) == [0])
        #expect(repeats(["day the for ready and awake am I"]) == [0])
    }

    @Test func theSameWordsNeverCountTwice() {
        #expect(repeats(["\(phrase) \(phrase) \(phrase)"]) == [3])
        #expect(repeats(["\(phrase) \(phrase)"]) == [2])
        #expect(repeats([phrase, phrase, phrase]) == [1, 1, 1])
        #expect(repeats([phrase, ""]) == [1, 0])
    }

    @Test func aRepeatMaySpanTwoTexts() {
        #expect(repeats(["I am awake", "and ready for the day"]) == [0, 1])
    }

    @Test func theCounterAddsUpFromItsStartingCount() {
        var counter = MantraCounter(phrase: phrase, count: 1)
        #expect(counter.addFinal(phrase) == 1)
        #expect(counter.count == 2)
        #expect(MantraMatcher.repeats == 3)
    }

    @Test func threeQuartersOfTheWordsRoundedUpAreNeeded() {
        #expect(repeats(["rise and shine"], phrase: "rise and shine") == [1])
        #expect(repeats(["rise and"], phrase: "rise and shine") == [0])
        #expect(repeats(["get out of"], phrase: "get out of bed") == [1])
        #expect(repeats(["get out"], phrase: "get out of bed") == [0])
    }

    // MARK: Attempts

    @Test func broadcastSpeechIsNoAttempt() {
        for sentence in broadcast {
            #expect(attempts(sentence) == 0, "\(sentence)")
        }
        #expect(attempts(broadcast.joined(separator: " ")) == 0)
    }

    @Test func sayingThePhraseOrAClearHalfIsAnAttempt() {
        #expect(attempts("I am awake and ready") == 1)
        #expect(attempts("am awake and ready for") == 1)
        #expect(attempts("I'm a wake and ready for a day") == 1)
        #expect(attempts(phrase) == 1)
        #expect(attempts("\(phrase) \(phrase)") == 2)
    }

    @Test func aPhraseOfShortCommonWordsCanStillBeAttempted() {
        #expect(attempts("I am up now", phrase: "I am up now") == 1)
        #expect(attempts("I am up", phrase: "I am up now") == 1)
        #expect(attempts("I am", phrase: "I am up now") == 0)
        #expect(attempts("are you up there", phrase: "I am up now") == 0)
    }

    @Test func oneSayingIsOneAttemptWhateverComesBefore() {
        let distinctive = "bright birds sing every single morning"
        for lead in ["", "um", "um well", "um well okay", "um well okay so", "um well okay so then", "a b c d e f g"] {
            #expect(attempts("\(lead) \(distinctive)", phrase: distinctive) == 1, "\(lead)")
        }
    }

    @Test func aHalfSayingAndThenAFullOneAreTwoAttempts() {
        #expect(attempts("I am awake and ready \(phrase)") == 2)
    }

    @Test func theTrackerReportsOneSpokenAttemptOnce() {
        var tracker = MantraAttemptTracker(phrase: phrase)
        let heard = ["I am", "I am awake and ready", phrase, phrase, phrase, phrase].map { tracker.heard($0) }
        #expect(heard == [false, true, false, false, false, false])
        let finished = tracker.finished(phrase)
        #expect(!finished)
        let next = tracker.heard(phrase)
        #expect(next)
    }

    @Test func aFinalTextWithANewAttemptCountsIt() {
        var tracker = MantraAttemptTracker(phrase: phrase)
        let first = tracker.finished(phrase)
        let second = tracker.finished(phrase)
        #expect(first && second)
    }

    @Test(.timeLimit(.minutes(1))) func aVeryLongTranscriptIsHandled() {
        let text = (0..<5000).map { "word\($0 % 97)" }.joined(separator: " ")
        #expect(repeats([text, phrase]) == [0, 1])
        #expect(attempts(text) == 0)
    }
}

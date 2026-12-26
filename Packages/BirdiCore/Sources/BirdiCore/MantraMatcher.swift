import Foundation

/// Fuzzy word matching for the spoken phrase (HS-05, D-13).
public enum MantraMatcher {
    /// The share of the phrase's words, rounded up, that have to be heard in order for one repeat.
    public static let requiredShare = 0.75
    /// How often the phrase has to be said (D-14).
    public static let repeats = 3

    /// Short everyday English words. They are in nearly every sentence, so hearing them says little.
    public static let commonWords: Set<String> = [
        "a", "an", "the",
        "i", "you", "he", "she", "it", "we", "they", "me", "him", "her", "us", "them", "my", "your", "his", "its",
        "our", "their", "this", "that", "these", "those",
        "am", "is", "are", "was", "were", "be", "been", "being",
        "do", "does", "did", "doing", "done", "have", "has", "had", "having",
        "of", "to", "in", "on", "at", "for", "with", "from", "by", "about", "as", "into", "over", "under",
        "and", "or", "but", "so", "if", "because", "than", "then",
        "up", "now", "here", "there", "all",
    ]

    /// Lowercased words of letters and digits, with "I'm" written out.
    public static func words(_ text: String) -> [String] {
        let expanded = text.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "i'm", with: "i am")
        return expanded.split(whereSeparator: \.isWhitespace)
            .map { part in String(part.filter { $0.isLetter || $0.isNumber }) }
            .filter { !$0.isEmpty }
    }

    /// Equal, or both at least 4 letters long and one insertion, deletion or substitution apart.
    public static func isMatch(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let (short, long) = a.count <= b.count ? (Array(a), Array(b)) : (Array(b), Array(a))
        guard short.count >= 4, long.count - short.count <= 1 else { return false }
        var start = 0
        while start < short.count && short[start] == long[start] { start += 1 }
        // Past the first difference the rest must be equal: one letter replaced, or one extra in the longer word.
        let skipped = short.count == long.count ? 1 : 0
        return short.dropFirst(start + skipped).elementsEqual(long.dropFirst(start + 1))
    }

    /// How often `text` holds a real spoken attempt at the phrase (D-03).
    ///
    /// Common words alone are not enough: "the", "and" and "for" are in nearly every broadcast sentence, and one
    /// false attempt a minute would keep the phone silent for the whole 30 minutes. So half of the phrase has to be
    /// heard in order, never fewer than 3 words, and half of its distinctive words with it. A phrase with no
    /// distinctive word needs `requiredShare` of its words instead.
    public static func attempts(in text: String, phrase: String) -> Int {
        let target = MantraPhrase(phrase)
        guard target.count > 0 else { return 0 }
        let distinctive = target.isDistinctive.filter { $0 }.count
        let needed =
            distinctive == 0
            ? target.share(requiredShare)
            : max(3, target.share(0.5))
        let neededDistinctive = (distinctive + 1) / 2

        let heard = words(text)
        var found = 0
        var start = 0
        while start < heard.count {
            guard let hit = target.shortestHit(heard, from: start, needed, neededDistinctive) else {
                start += 1
                continue
            }
            // Drop leading words that add nothing, then take all of the phrase that follows, so that one saying
            // with other words before it is not split into two attempts.
            var tight = start
            while tight + 1 < hit.end, target.matched(heard[(tight + 1)..<hit.end]) == hit.total { tight += 1 }
            found += 1
            start = target.fullestEnd(heard, from: tight)
        }
        return found
    }
}

/// Reports each spoken attempt once while the recognizer repeats and revises the text of one utterance.
public struct MantraAttemptTracker: Sendable {
    private let phrase: String
    /// Attempts the current, not yet final text has already shown.
    private var shown = 0

    public init(phrase: String) {
        self.phrase = phrase
    }

    /// Takes the current, not yet final text and returns true when it holds a new attempt.
    public mutating func heard(_ text: String) -> Bool {
        let found = MantraMatcher.attempts(in: text, phrase: phrase)
        guard found > shown else { return false }
        shown = found
        return true
    }

    /// Takes the final text of the utterance. The next text starts again from 0.
    public mutating func finished(_ text: String) -> Bool {
        let isNew = heard(text)
        shown = 0
        return isNew
    }
}

/// Counts the repeats of the phrase (D-14).
///
/// Pass finalized text only: a revised result holds the same words again and would count them twice.
public struct MantraCounter: Sendable {
    private let phrase: MantraPhrase
    /// Words heard that no repeat has used yet.
    private var unused: [String] = []
    public private(set) var count: Int

    public init(phrase: String, count: Int = 0) {
        self.phrase = MantraPhrase(phrase)
        self.count = count
    }

    /// Adds one finalized text and returns how many repeats it completed.
    public mutating func addFinal(_ text: String) -> Int {
        guard phrase.count > 0 else { return 0 }
        unused += MantraMatcher.words(text)
        let needed = phrase.share(MantraMatcher.requiredShare)
        var completed = 0
        var start = 0
        var firstUnused = 0
        while start < unused.count {
            if let hit = phrase.shortestHit(unused, from: start, needed, 0) {
                completed += 1
                start = hit.end
                firstUnused = hit.end
            } else {
                start += 1
            }
        }
        unused = Array(unused.dropFirst(firstUnused).suffix(phrase.window))
        count += completed
        return completed
    }
}

/// The words of a phrase and the longest common subsequence of a stretch of heard words with them.
private struct MantraPhrase: Sendable {
    private let words: [String]
    let isDistinctive: [Bool]

    init(_ phrase: String) {
        words = MantraMatcher.words(phrase)
        isDistinctive = words.map { !MantraMatcher.commonWords.contains($0) }
    }

    var count: Int { words.count }
    /// The longest stretch of heard words looked at for one saying of the phrase.
    var window: Int { words.count + 2 }

    func share(_ share: Double) -> Int {
        Int((Double(words.count) * share).rounded(.up))
    }

    /// `rows[j][d]` is the most words of the first `j` phrase words matched in order while matching `d` distinctive
    /// ones, or -1 when that is not possible.
    private typealias Rows = [[Int]]

    private func emptyRows() -> Rows {
        let distinctive = isDistinctive.filter { $0 }.count
        var row = [Int](repeating: -1, count: distinctive + 1)
        row[0] = 0
        return [[Int]](repeating: row, count: words.count + 1)
    }

    private func add(_ heard: String, to rows: inout Rows) {
        let previous = rows
        for j in words.indices {
            let matches = MantraMatcher.isMatch(heard, words[j])
            let step = isDistinctive[j] ? 1 : 0
            for d in rows[j + 1].indices {
                var best = max(previous[j + 1][d], rows[j][d])
                if matches, d >= step, previous[j][d - step] >= 0 {
                    best = max(best, previous[j][d - step] + 1)
                }
                rows[j + 1][d] = best
            }
        }
    }

    /// The shortest stretch from `start` with `needed` matches, `neededDistinctive` of them distinctive.
    func shortestHit(_ heard: [String], from start: Int, _ needed: Int, _ neededDistinctive: Int)
        -> (end: Int, total: Int)?
    {
        var rows = emptyRows()
        for index in start..<min(start + window, heard.count) {
            add(heard[index], to: &rows)
            let total = rows[words.count].dropFirst(neededDistinctive).max() ?? -1
            if total >= needed { return (index + 1, total) }
        }
        return nil
    }

    /// The most phrase words matched in order within `heard`.
    func matched(_ heard: ArraySlice<String>) -> Int {
        var rows = emptyRows()
        for word in heard { add(word, to: &rows) }
        return rows[words.count].max() ?? 0
    }

    /// Where the stretch from `start` that holds the most of the phrase ends, as early as possible.
    func fullestEnd(_ heard: [String], from start: Int) -> Int {
        var rows = emptyRows()
        var best = 0
        var end = start + 1
        for index in start..<min(start + window, heard.count) {
            add(heard[index], to: &rows)
            let total = rows[words.count].max() ?? 0
            if total > best {
                best = total
                end = index + 1
            }
        }
        return end
    }
}

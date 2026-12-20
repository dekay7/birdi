import Foundation

// What the Acknowledgements screen shows, built from the bundled sounds.json at run time (D-21, SET-03).
// The manifest is the only source, so a sound added to it is credited without another code change.

/// Where a credit points. Only an https URL with a host is a `link`; every other source is plain text, so a
/// manifest entry can never put a tappable `http:` or `javascript:` link on screen (T-02-04).
public enum CreditSource: Equatable, Sendable {
    case link(URL)
    case text(String)
}

public struct SoundCredit: Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var author: String
    public var licenseName: String
    public var source: CreditSource

    public init(id: String, title: String, author: String, licenseName: String, source: CreditSource) {
        self.id = id
        self.title = title
        self.author = author
        self.licenseName = licenseName
        self.source = source
    }
}

public struct SoundCreditSection: Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var credits: [SoundCredit]

    public init(id: String, title: String, credits: [SoundCredit]) {
        self.id = id
        self.title = title
        self.credits = credits
    }
}

public enum SoundCredits {
    public static let loopsHeader = "Pre-alarm sounds"
    public static let tonesHeader = "Alarm tones"
    public static let footer = "Sounds were trimmed, looped and converted for Birdi."
    public static let emptyTitle = "No credits to show"
    public static let emptyMessage = "Birdi could not read its sound list. Close and reopen Birdi."

    private static let generatedText = "Generated for Birdi"

    /// Loops first, then tones, each in manifest order. Spike entries are test files and are never listed,
    /// and a section with no credits is left out.
    public static func sections(from catalog: SoundCatalog) -> [SoundCreditSection] {
        let loops = catalog.sounds.filter { $0.kind == .loop }.map(credit(for:))
        let tones = catalog.sounds.filter { $0.kind == .tone }.map(credit(for:))
        var sections: [SoundCreditSection] = []
        if !loops.isEmpty {
            sections.append(SoundCreditSection(id: "loops", title: loopsHeader, credits: loops))
        }
        if !tones.isEmpty {
            sections.append(SoundCreditSection(id: "tones", title: tonesHeader, credits: tones))
        }
        return sections
    }

    /// The readable name of an allowed license id. An id that is not mapped shows as written, so nothing is
    /// relabeled as a license it is not (T-02-05).
    public static func licenseName(_ id: String) -> String {
        switch id {
        case "CC0-1.0": "CC0 1.0 (public domain)"
        case "CC-BY-4.0": "CC BY 4.0"
        case "CC-BY-3.0": "CC BY 3.0"
        default: id
        }
    }

    /// `https` with a host is a link. A `generated:` source reads "Generated for Birdi". Anything else is
    /// shown as the text it is.
    public static func source(_ raw: String) -> CreditSource {
        if raw.hasPrefix("generated:") {
            return .text(generatedText)
        }
        if let url = URL(string: raw),
            url.scheme?.lowercased() == "https",
            let host = url.host, !host.isEmpty
        {
            return .link(url)
        }
        return .text(raw)
    }

    private static func credit(for entry: SoundEntry) -> SoundCredit {
        SoundCredit(
            id: entry.id,
            title: entry.title,
            author: entry.author,
            licenseName: licenseName(entry.license),
            source: source(entry.sourceURL)
        )
    }
}

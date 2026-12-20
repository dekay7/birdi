import Foundation

// Placeholder so the RED tests compile and fail on their assertions. The real behavior arrives in the GREEN commit.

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
}

public struct SoundCreditSection: Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var credits: [SoundCredit]
}

public enum SoundCredits {
    public static let footer = ""
    public static let emptyTitle = ""
    public static let emptyMessage = ""
    public static let loopsHeader = ""
    public static let tonesHeader = ""

    public static func sections(from catalog: SoundCatalog) -> [SoundCreditSection] { [] }
    public static func licenseName(_ id: String) -> String { "" }
    public static func source(_ raw: String) -> CreditSource { .text("") }
}

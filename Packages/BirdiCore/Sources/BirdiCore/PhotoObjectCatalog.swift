import Foundation

public struct PhotoObject: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let sentenceName: String
    public let labels: [String]
    public let isDefault: Bool
}

public enum PhotoObjectCatalog {
    public static let all: [PhotoObject] = []
    public static var defaultIDs: [String] { [] }
    public static func object(id: String) -> PhotoObject? { nil }
    public static func migrated(_ stored: [String]) -> [String] { stored }
    public static func pick<G: RandomNumberGenerator>(from ids: [String], using generator: inout G) -> PhotoObject {
        PhotoObject(id: "", name: "", sentenceName: "", labels: [], isDefault: false)
    }
    public static func matches(_ labels: [String], object: PhotoObject) -> Bool { false }
}

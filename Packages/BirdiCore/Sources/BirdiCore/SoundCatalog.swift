import Foundation

// Runtime view of Birdi/Resources/Sounds/sounds.json (FND-04). Tone file names come from the manifest,
// never from hard-coded strings, so a tone cannot ship without a manifest entry.

public enum SoundKind: String, Codable, Sendable {
    case tone
    case loop
    case spike
}

public struct SoundEntry: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var file: String
    public var kind: SoundKind
    public var title: String
    public var author: String
    public var sourceURL: String
    public var license: String

    public init(
        id: String,
        file: String,
        kind: SoundKind,
        title: String,
        author: String = "",
        sourceURL: String = "",
        license: String = ""
    ) {
        self.id = id
        self.file = file
        self.kind = kind
        self.title = title
        self.author = author
        self.sourceURL = sourceURL
        self.license = license
    }

    private enum CodingKeys: String, CodingKey {
        case id, file, kind, title, author, sourceURL, license
    }

    /// `id`, `file`, `kind` and `title` are required; provenance fields default to empty.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        file = try c.decode(String.self, forKey: .file)
        kind = try c.decode(SoundKind.self, forKey: .kind)
        title = try c.decode(String.self, forKey: .title)
        author = try c.decodeIfPresent(String.self, forKey: .author) ?? ""
        sourceURL = try c.decodeIfPresent(String.self, forKey: .sourceURL) ?? ""
        license = try c.decodeIfPresent(String.self, forKey: .license) ?? ""
    }
}

public struct SoundCatalog: Sendable, Equatable {
    public var schemaVersion: Int
    public var sounds: [SoundEntry]

    public static let empty = SoundCatalog(schemaVersion: 0, sounds: [])

    public init(schemaVersion: Int, sounds: [SoundEntry]) {
        self.schemaVersion = schemaVersion
        self.sounds = sounds
    }

    /// Wraps an entry so one bad element is skipped instead of failing the whole manifest.
    private struct LossyEntry: Decodable {
        let entry: SoundEntry?
        init(from decoder: Decoder) throws {
            entry = try? SoundEntry(from: decoder)
        }
    }

    private struct Manifest: Decodable {
        let schemaVersion: Int
        let sounds: [LossyEntry]
    }

    /// Parses the manifest. Entries with an unknown kind or missing required fields are dropped;
    /// malformed JSON throws.
    public static func decode(_ data: Data) throws -> SoundCatalog {
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        return SoundCatalog(schemaVersion: manifest.schemaVersion, sounds: manifest.sounds.compactMap(\.entry))
    }

    /// Entries of kind `tone`, in manifest order.
    public var tones: [SoundEntry] {
        sounds.filter { $0.kind == .tone }
    }

    public func entry(id: String) -> SoundEntry? {
        sounds.first { $0.id == id }
    }

    /// File name AlarmKit should play for a tone id, or nil when the id is unknown or is not a tone
    /// (T-01-30). Callers then schedule with the default sound, so a missing tone never blocks an alarm.
    /// Spike variants resolve too because the AlarmKit Lab plays them.
    public func alarmToneFileName(for toneID: String) -> String? {
        guard let entry = entry(id: toneID), entry.kind == .tone || entry.kind == .spike else { return nil }
        // The manifest names a bundled file, never a path.
        guard !entry.file.isEmpty, !entry.file.contains("/") else { return nil }
        return entry.file
    }

    /// File name of the bundled pre-alarm loop for an id, or nil when the id is unknown or is not a loop.
    /// Callers then play nothing (D-16).
    public func loopFileName(for loopID: String) -> String? {
        guard let entry = entry(id: loopID), entry.kind == .loop else { return nil }
        // The manifest names a bundled file, never a path.
        guard !entry.file.isEmpty, !entry.file.contains("/") else { return nil }
        return entry.file
    }
}

/// Pre-alarm soundscape loops (DEC-05): five shipped recordings, in picker order.
public enum PreAlarmLoop {
    public static let ids = ["gentle_birds", "soft_rain", "ocean_waves", "forest_stream", "morning_forest"]

    /// "morning_forest" becomes "Morning Forest".
    public static func title(for id: String) -> String {
        id.split(separator: "_")
            .map { word in word.prefix(1).uppercased() + word.dropFirst() }
            .joined(separator: " ")
    }
}

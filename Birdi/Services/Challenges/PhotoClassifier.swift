import BirdiCore
import Foundation
import ImageIO
import Vision

// Labels and capture date from photo data (HS-06, HS-07), behind a seam so Photo Hunt runs in CI against
// `FakePhotoClassifier`. The camera and the picker both end here. A photo exists only as `Data` in memory and is
// dropped after the check: nothing here saves it, adds it to the library or logs it.

struct ScoredLabel: Sendable, Equatable {
    var name: String
    var confidence: Float
}

struct PhotoReading: Sendable, Equatable {
    /// The classifier's identifiers that count, spelled as it spells them.
    var labels: [String]
    /// The 5 most confident ones whether or not they count, for the test screen.
    var topLabels: [ScoredLabel]
    /// From the EXIF capture date, or nil when the photo has none.
    var takenAt: Date?
}

enum PhotoReadError: Error, Equatable {
    case unreadable
}

@MainActor
protocol PhotoClassifying: AnyObject {
    func read(_ data: Data) async throws -> PhotoReading
}

/// Vision's built-in classifier.
@MainActor
final class VisionPhotoClassifier: PhotoClassifying {
    /// The longest side decoded, so a huge image cannot use up the memory.
    nonisolated static let maxPixels = 2048

    func read(_ data: Data) async throws -> PhotoReading {
        try await Self.classify(data)
    }

    /// Off the main actor: decoding and classifying take a while.
    private nonisolated static func classify(_ data: Data) async throws -> PhotoReading {
        guard let source = source(of: data) else { throw PhotoReadError.unreadable }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw PhotoReadError.unreadable
        }
        let properties = properties(of: source)
        let orientation = (properties[kCGImagePropertyOrientation] as? UInt32)
            .flatMap(CGImagePropertyOrientation.init(rawValue:))
        let observations = try await ClassifyImageRequest().perform(on: image, orientation: orientation)
        return PhotoReading(
            labels: observations.filter { $0.hasMinimumRecall(0.01, forPrecision: 0.9) }.map(\.identifier),
            topLabels: observations.sorted { $0.confidence > $1.confidence }.prefix(5)
                .map { ScoredLabel(name: $0.identifier, confidence: $0.confidence) },
            takenAt: captureDate(in: properties))
    }

    /// The instant the photo says it was taken.
    nonisolated static func captureDate(of data: Data) -> Date? {
        source(of: data).flatMap { captureDate(in: properties(of: $0)) }
    }

    private nonisolated static func source(of data: Data) -> CGImageSource? {
        guard !data.isEmpty, let source = CGImageSourceCreateWithData(data as CFData, nil),
            CGImageSourceGetCount(source) > 0
        else { return nil }
        return source
    }

    private nonisolated static func properties(of source: CGImageSource) -> [CFString: Any] {
        CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    }

    private nonisolated static func captureDate(in properties: [CFString: Any]) -> Date? {
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        return PhotoRules.captureDate(
            original: exif?[kCGImagePropertyExifDateTimeOriginal] as? String,
            offset: exif?[kCGImagePropertyExifOffsetTimeOriginal] as? String,
            timeZone: .current)
    }
}

/// A classifier that answers as told, for tests and previews.
@MainActor
final class FakePhotoClassifier: PhotoClassifying {
    var reading = PhotoReading(labels: [], topLabels: [], takenAt: nil)
    var failure: PhotoReadError?
    private(set) var reads = 0

    nonisolated init() {}

    func read(_ data: Data) async throws -> PhotoReading {
        reads += 1
        if let failure { throw failure }
        return reading
    }
}

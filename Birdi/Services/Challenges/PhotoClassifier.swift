import Foundation

// Labels and capture date from photo data (HS-06, HS-07). Stub: the classifier follows.

struct ScoredLabel: Sendable, Equatable {
    var name: String
    var confidence: Float
}

struct PhotoReading: Sendable, Equatable {
    var labels: [String]
    var topLabels: [ScoredLabel]
    var takenAt: Date?
}

enum PhotoReadError: Error, Equatable {
    case unreadable
}

@MainActor
protocol PhotoClassifying: AnyObject {
    func read(_ data: Data) async throws -> PhotoReading
}

@MainActor
final class VisionPhotoClassifier: PhotoClassifying {
    func read(_ data: Data) async throws -> PhotoReading {
        PhotoReading(labels: [], topLabels: [], takenAt: nil)
    }

    nonisolated static func captureDate(of data: Data) -> Date? { nil }
}

@MainActor
final class FakePhotoClassifier: PhotoClassifying {
    var reading = PhotoReading(labels: [], topLabels: [], takenAt: nil)
    var failure: PhotoReadError?
    private(set) var reads = 0

    nonisolated init() {}

    func read(_ data: Data) async throws -> PhotoReading { reading }
}

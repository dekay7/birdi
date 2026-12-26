import BirdiCore
import ImageIO
import UIKit
import UniformTypeIdentifiers
import Vision
import XCTest

@testable import Birdi

/// Photo data to labels and a date (HS-06, HS-07).
@MainActor
final class PhotoClassifierTests: XCTestCase {
    /// A small JPEG, with EXIF capture fields when given.
    private func jpeg(original: String? = nil, offset: String? = nil) throws -> Data {
        let size = CGSize(width: 64, height: 64)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        let cgImage = try XCTUnwrap(image.cgImage)
        let data = NSMutableData()
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        var exif: [CFString: Any] = [:]
        exif[kCGImagePropertyExifDateTimeOriginal] = original
        exif[kCGImagePropertyExifOffsetTimeOriginal] = offset
        CGImageDestinationAddImage(destination, cgImage, [kCGImagePropertyExifDictionary: exif] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    /// Reads with the real classifier. A simulator that cannot classify skips the test instead of passing it.
    private func read(_ data: Data) async throws -> PhotoReading {
        do {
            return try await VisionPhotoClassifier().read(data)
        } catch let error as PhotoReadError {
            throw error
        } catch {
            throw XCTSkip("Vision cannot classify in this simulator: \(error)")
        }
    }

    func testEveryCatalogLabelIsOneTheClassifierKnows() throws {
        let supported = Set(ClassifyImageRequest().supportedIdentifiers)
        try XCTSkipIf(
            supported.isEmpty,
            "Vision lists no identifiers in this simulator. Plan 03-15 must show the label check on the phone.")
        for object in PhotoObjectCatalog.all {
            for label in object.labels {
                XCTAssertTrue(supported.contains(label), "\(label) of \(object.id) is not a classifier label")
            }
        }
    }

    func testTheCaptureDateComesFromTheEXIFDateAndOffset() throws {
        let data = try jpeg(original: "2026:12:22 07:05:00", offset: "+01:00")
        let expected = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-22T06:05:00Z"))
        XCTAssertEqual(VisionPhotoClassifier.captureDate(of: data), expected)
    }

    func testAPhotoWithoutEXIFHasNoDate() throws {
        XCTAssertNil(VisionPhotoClassifier.captureDate(of: try jpeg()))
    }

    func testReadingGivesTheDateAndAtMostFiveTopLabels() async throws {
        let reading = try await read(try jpeg(original: "2026:12:22 07:05:00", offset: "+01:00"))
        XCTAssertEqual(reading.takenAt, ISO8601DateFormatter().date(from: "2026-12-22T06:05:00Z"))
        XCTAssertFalse(reading.topLabels.isEmpty)
        XCTAssertLessThanOrEqual(reading.topLabels.count, 5)
        XCTAssertEqual(reading.topLabels.map(\.confidence), reading.topLabels.map(\.confidence).sorted(by: >))
    }

    func testDataThatIsNoImageIsUnreadable() async throws {
        let random = Data((0..<100).map { UInt8(truncatingIfNeeded: $0 &* 73 &+ 11) })
        for data in [Data(), random, Data("This is a text file.".utf8)] {
            do {
                _ = try await VisionPhotoClassifier().read(data)
                XCTFail("\(data.count) bytes that are no image were read")
            } catch {
                XCTAssertEqual(error as? PhotoReadError, .unreadable)
            }
        }
    }

    func testReadingWritesNoFile() async throws {
        let folders = [
            FileManager.default.temporaryDirectory,
            try XCTUnwrap(FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first),
        ]
        func files() -> Set<String> {
            Set(folders.flatMap { (try? FileManager.default.subpathsOfDirectory(atPath: $0.path)) ?? [] })
        }
        let data = try jpeg()
        // The first read may make the system compile and cache its model.
        _ = try await read(data)
        let before = files()
        _ = try await read(data)
        XCTAssertEqual(files(), before)
    }

    func testTheFakeAnswersWhatItWasGiven() async throws {
        let fake = FakePhotoClassifier()
        fake.reading = PhotoReading(labels: ["mug"], topLabels: [], takenAt: nil)
        let reading = try await fake.read(Data([1, 2, 3]))
        XCTAssertEqual(reading.labels, ["mug"])
        fake.failure = PhotoReadError.unreadable
        do {
            _ = try await fake.read(Data())
            XCTFail("the fake did not fail")
        } catch {
            XCTAssertEqual(error as? PhotoReadError, .unreadable)
        }
        XCTAssertEqual(fake.reads, 2)
    }
}

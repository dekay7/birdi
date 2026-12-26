import BirdiCore
import XCTest

@testable import Birdi

/// Checks the built app bundle: the tone files and manifest sit at the bundle root where AlarmKit can find
/// a tone by file name, and the Info.plist carries the AlarmKit usage description.
final class AppBundleTests: XCTestCase {
    /// Unit tests are hosted in the app, so the main bundle is Birdi.app.
    private var appBundle: Bundle { Bundle.main }

    func testToneAndManifestAreAtBundleRoot() {
        XCTAssertNotNil(appBundle.url(forResource: "crisp_chime", withExtension: "caf"))
        XCTAssertNotNil(appBundle.url(forResource: "sounds", withExtension: "json"))
    }

    func testAlarmKitUsageDescriptionIsPresent() {
        let text = appBundle.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") as? String
        XCTAssertFalse((text ?? "").isEmpty)
    }

    /// iOS ends an app that opens the camera or the microphone without a reason text.
    func testChallengeUsageDescriptionsArePresent() {
        for key in [
            "NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription",
        ] {
            let text = appBundle.object(forInfoDictionaryKey: key) as? String
            XCTAssertFalse((text ?? "").isEmpty, "\(key) is missing or empty")
        }
    }

    func testEveryToneInTheManifestResolvesInTheBundle() throws {
        let manifestURL = try XCTUnwrap(appBundle.url(forResource: "sounds", withExtension: "json"))
        let catalog = try SoundCatalog.decode(Data(contentsOf: manifestURL))
        XCTAssertEqual(catalog.tones.count, 2)
        for tone in catalog.tones {
            let name = (tone.file as NSString).deletingPathExtension
            let ext = (tone.file as NSString).pathExtension
            XCTAssertNotNil(
                appBundle.url(forResource: name, withExtension: ext),
                "\(tone.file) is listed in sounds.json but missing from the app bundle"
            )
        }
    }

    func testEveryLoopInTheManifestResolvesInTheBundle() throws {
        let manifestURL = try XCTUnwrap(appBundle.url(forResource: "sounds", withExtension: "json"))
        let catalog = try SoundCatalog.decode(Data(contentsOf: manifestURL))
        let loops = catalog.sounds.filter { $0.kind == .loop }
        XCTAssertFalse(loops.isEmpty, "sounds.json lists no pre-alarm loop")
        XCTAssertEqual(loops.map(\.id), PreAlarmLoop.ids, "the manifest loops are the pre-alarm picker's ids, in order")
        for loop in loops {
            let name = (loop.file as NSString).deletingPathExtension
            let ext = (loop.file as NSString).pathExtension
            XCTAssertEqual(ext, "m4a", "\(loop.id) is not an .m4a file")
            XCTAssertNotNil(
                appBundle.url(forResource: name, withExtension: ext),
                "\(loop.file) is listed in sounds.json but missing from the app bundle"
            )
        }
    }
}

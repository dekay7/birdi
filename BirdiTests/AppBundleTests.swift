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
}

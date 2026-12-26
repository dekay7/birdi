import AVFoundation
import XCTest

@testable import Birdi

/// Camera and microphone access behind their seam: how the system's answers are read, and that iOS is only
/// asked when it has not been asked before.
@MainActor
final class ChallengePermissionTests: XCTestCase {
    func testCameraAnswersMapAndRestrictedCountsAsDenied() {
        XCTAssertEqual(ChallengeAccess(camera: .authorized), .authorized)
        XCTAssertEqual(ChallengeAccess(camera: .denied), .denied)
        XCTAssertEqual(ChallengeAccess(camera: .restricted), .denied)
        XCTAssertEqual(ChallengeAccess(camera: .notDetermined), .notDetermined)
    }

    func testMicrophoneAnswersMap() {
        XCTAssertEqual(ChallengeAccess(microphone: .granted), .authorized)
        XCTAssertEqual(ChallengeAccess(microphone: .denied), .denied)
        XCTAssertEqual(ChallengeAccess(microphone: .undetermined), .notDetermined)
    }

    func testAnUnknownSystemValueIsDenied() throws {
        let camera = try XCTUnwrap(AVAuthorizationStatus(rawValue: 99))
        XCTAssertEqual(ChallengeAccess(camera: camera), .denied)
    }

    func testRequestWithAnAnswerAlreadyGivenDoesNotAskAgain() async {
        for answer in [ChallengeAccess.authorized, .denied] {
            var asked: [ChallengeResource] = []
            let permissions = SystemChallengePermissions(
                read: { _ in answer },
                ask: { resource in
                    asked.append(resource)
                    return true
                })
            let result = await permissions.request(.camera)
            XCTAssertEqual(result, answer)
            XCTAssertTrue(asked.isEmpty)
        }
    }

    func testRequestAsksOnceWhenIOSHasNotAsked() async {
        var asked: [ChallengeResource] = []
        let permissions = SystemChallengePermissions(
            read: { _ in .notDetermined },
            ask: { resource in
                asked.append(resource)
                return resource == .camera
            })
        let camera = await permissions.request(.camera)
        let microphone = await permissions.request(.microphone)
        XCTAssertEqual(camera, .authorized)
        XCTAssertEqual(microphone, .denied)
        XCTAssertEqual(asked, [.camera, .microphone])
    }

    func testReadingNeverAsks() {
        var asked = false
        let permissions = SystemChallengePermissions(
            read: { _ in .notDetermined },
            ask: { _ in
                asked = true
                return true
            })
        XCTAssertEqual(permissions.status(.microphone), .notDetermined)
        XCTAssertFalse(asked)
    }

    func testTheFakeAnswersAndRecordsEveryRequest() async {
        let permissions = FakeChallengePermissions()
        permissions.answers[.camera] = .denied
        XCTAssertEqual(permissions.status(.camera), .notDetermined)
        let result = await permissions.request(.camera)
        XCTAssertEqual(result, .denied)
        XCTAssertEqual(permissions.status(.camera), .denied)
        XCTAssertEqual(permissions.requested, [.camera])
    }
}

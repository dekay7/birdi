import XCTest

@testable import Birdi

/// The "Open challenge" button of a Heavy Sleeper alarm (HS-13). AlarmKit itself is checked on a device.
@MainActor
final class AlarmKitEngineTests: XCTestCase {
    private var launch: ChallengeLaunch { ChallengeLaunch.shared }

    override func setUp() async throws {
        _ = launch.take()
    }

    // MARK: The intent

    func testTheIntentLeavesItsAlarmIDAsARequest() async throws {
        let id = UUID()
        let before = launch.requestCount

        _ = try await OpenChallengeIntent(alarmID: id).perform()

        XCTAssertEqual(launch.requestedAlarmKitID, id)
        XCTAssertEqual(launch.requestCount, before + 1)
    }

    func testAnEmptyOrMalformedIDStillCountsAsARequest() async throws {
        for raw in ["", "not-a-uuid"] {
            let before = launch.requestCount
            var intent = OpenChallengeIntent()
            intent.alarmID = raw

            _ = try await intent.perform()

            XCTAssertNil(launch.requestedAlarmKitID, raw)
            XCTAssertEqual(launch.requestCount, before + 1, raw)
        }
    }

    func testTheLaterOfTwoRequestsIsKeptUntilTaken() async throws {
        let first = UUID()
        let second = UUID()

        _ = try await OpenChallengeIntent(alarmID: first).perform()
        _ = try await OpenChallengeIntent(alarmID: second).perform()

        XCTAssertEqual(launch.take(), second)
        XCTAssertNil(launch.take())
        XCTAssertNil(launch.requestedAlarmKitID)
    }
}

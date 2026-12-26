import BirdiCore
import XCTest

@testable import Birdi

final class ChallengeSessionStoreTests: XCTestCase {
    private let key = "birdi.challengeSessions.v1"

    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
    }

    private func session(at seconds: TimeInterval) -> ChallengeSession {
        ChallengeSession(
            ref: OccurrenceRef(alarmID: UUID(), originalFireDate: Date(timeIntervalSince1970: seconds)),
            label: "Up", tapSeed: 7)
    }

    func testRecordsSurviveARoundTripOldestFirst() throws {
        let store = ChallengeSessionStore(defaults: makeDefaults())
        let first = session(at: 100)
        let second = session(at: 200)

        store.save([second, first])

        XCTAssertEqual(try store.load(), [first, second])
    }

    func testNothingStoredIsAnEmptyList() throws {
        XCTAssertEqual(try ChallengeSessionStore(defaults: makeDefaults()).load(), [])
    }

    func testOneBadRecordIsSkippedAndTheOthersLoad() throws {
        let defaults = makeDefaults()
        let good = session(at: 100)
        let encoded = String(decoding: try JSONEncoder().encode(good), as: UTF8.self)
        defaults.set(Data("[{\"label\":\"no ref\"},\(encoded)]".utf8), forKey: key)

        XCTAssertEqual(try ChallengeSessionStore(defaults: defaults).load(), [good])
    }

    func testBytesThatAreNotAListThrow() {
        let defaults = makeDefaults()
        defaults.set(Data("{ not valid".utf8), forKey: key)

        XCTAssertThrowsError(try ChallengeSessionStore(defaults: defaults).load())
    }

    func testUpdateChangesOneRecordAndLeavesUnreadableBytesAlone() throws {
        let defaults = makeDefaults()
        let store = ChallengeSessionStore(defaults: defaults)
        let first = session(at: 100)
        store.save([first, session(at: 200)])

        store.update(first.ref) { $0.progress = 3 }
        XCTAssertEqual(try store.load().map(\.progress), [3, 0])

        defaults.set(Data("x".utf8), forKey: key)
        store.update(first.ref) { $0.progress = 9 }
        XCTAssertEqual(defaults.data(forKey: key), Data("x".utf8))
    }
}

import BirdiShared
import XCTest

@testable import Birdi

final class ScheduledOccurrenceStoreTests: XCTestCase {
    private let key = "birdi.scheduledOccurrences.v1"

    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "birdi.tests.\(UUID().uuidString)")!
    }

    private func entry(
        alarm: String,
        at seconds: TimeInterval,
        kind: OccurrenceKind = .primary,
        kitID: String = "00000000-0000-0000-0000-0000000000AA"
    ) -> ScheduledOccurrence {
        let fire = Date(timeIntervalSince1970: seconds)
        return ScheduledOccurrence(
            alarmKitID: UUID(uuidString: kitID)!,
            occurrence: Occurrence(
                alarmID: UUID(uuidString: alarm)!,
                fireDate: fire,
                kind: kind,
                originalFireDate: fire
            )
        )
    }

    func testMissingValueLoadsAsNoEntries() {
        let store = ScheduledOccurrenceStore(defaults: makeDefaults())
        XCTAssertTrue(store.load().isEmpty)
    }

    func testCorruptBytesLoadAsNoEntries() {
        let defaults = makeDefaults()
        let store = ScheduledOccurrenceStore(defaults: defaults)
        defaults.set(Data("{ not valid".utf8), forKey: key)
        XCTAssertTrue(store.load().isEmpty)

        defaults.set(Data("[{\"alarmKitID\": 5}]".utf8), forKey: key)
        XCTAssertTrue(store.load().isEmpty)

        defaults.set("a string, not data", forKey: key)
        XCTAssertTrue(store.load().isEmpty)
    }

    func testSaveThenLoadRoundTrips() {
        let store = ScheduledOccurrenceStore(defaults: makeDefaults())
        let a = entry(alarm: "00000000-0000-0000-0000-000000000001", at: 1_000.5)
        let b = entry(
            alarm: "00000000-0000-0000-0000-000000000002",
            at: 2_000,
            kind: .wakeUpCheck,
            kitID: "00000000-0000-0000-0000-0000000000BB"
        )
        store.save([a, b])
        XCTAssertEqual(store.load(), [a, b])
    }

    func testSavedOrderIsFireDateThenAlarmIDThenKind() {
        let store = ScheduledOccurrenceStore(defaults: makeDefaults())
        let a1 = "00000000-0000-0000-0000-000000000001"
        let a2 = "00000000-0000-0000-0000-000000000002"
        let late = entry(alarm: a1, at: 3_000)
        let tieHighID = entry(alarm: a2, at: 2_000, kitID: "00000000-0000-0000-0000-0000000000B1")
        let tieLowIDPrimary = entry(alarm: a1, at: 2_000, kitID: "00000000-0000-0000-0000-0000000000B2")
        let tieLowIDCheck = entry(
            alarm: a1,
            at: 2_000,
            kind: .wakeUpCheck,
            kitID: "00000000-0000-0000-0000-0000000000B3"
        )
        let early = entry(alarm: a2, at: 1_000)

        store.save([late, tieHighID, tieLowIDCheck, early, tieLowIDPrimary])

        // Same fire date: lower alarm ID first, then "primary" before "wakeUpCheck".
        XCTAssertEqual(store.load(), [early, tieLowIDPrimary, tieLowIDCheck, tieHighID, late])
    }

    func testTheSameSetProducesTheSameBytesWhateverTheInputOrder() {
        let defaultsA = makeDefaults()
        let defaultsB = makeDefaults()
        let a1 = "00000000-0000-0000-0000-000000000001"
        let a2 = "00000000-0000-0000-0000-000000000002"
        let entries = [
            entry(alarm: a1, at: 10, kitID: "00000000-0000-0000-0000-0000000000C1"),
            entry(alarm: a2, at: 10, kitID: "00000000-0000-0000-0000-0000000000C2"),
            entry(alarm: a1, at: 5, kitID: "00000000-0000-0000-0000-0000000000C3"),
            entry(alarm: a2, at: 20, kind: .wakeUpCheck, kitID: "00000000-0000-0000-0000-0000000000C4"),
        ]
        ScheduledOccurrenceStore(defaults: defaultsA).save(entries)
        ScheduledOccurrenceStore(defaults: defaultsB).save(entries.reversed())

        XCTAssertEqual(defaultsA.data(forKey: key), defaultsB.data(forKey: key))
        XCTAssertNotNil(defaultsA.data(forKey: key))
    }

    func testSavingAnEmptyListClearsTheEntries() {
        let store = ScheduledOccurrenceStore(defaults: makeDefaults())
        store.save([entry(alarm: "00000000-0000-0000-0000-000000000001", at: 1)])
        store.save([])
        XCTAssertTrue(store.load().isEmpty)
    }

    func testTheDefaultKeyIsTheVersionedPerDeviceKey() {
        let defaults = makeDefaults()
        ScheduledOccurrenceStore(defaults: defaults)
            .save([entry(alarm: "00000000-0000-0000-0000-000000000001", at: 1)])
        XCTAssertNotNil(defaults.data(forKey: "birdi.scheduledOccurrences.v1"))
    }
}

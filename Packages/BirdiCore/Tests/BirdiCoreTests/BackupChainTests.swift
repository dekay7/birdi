import Foundation
import Testing
@testable import BirdiCore

// The backup chain of a Heavy Sleeper alarm (HS-09, HS-12). The alarm rings at 07:00 in New York.

private let ny = makeCalendar("America/New_York")
private let idA = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
private let idB = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

private func at(_ hour: Int, _ minute: Int, _ second: Int = 0, day: Int = 22) -> Date {
    makeDate(ny, 2026, 12, day, hour, minute, second)
}

private func source(
    _ alarm: UUID = idA, at ring: Date = at(7, 0), startAfter: Date? = nil, cancelled: [Date] = [],
    active: Bool = false
) -> ChainSource {
    ChainSource(
        ref: OccurrenceRef(alarmID: alarm, originalFireDate: ring), startAfter: startAfter ?? ring,
        cancelled: cancelled, isActive: active)
}

private func chain(_ sources: [ChainSource], others: [Date] = [], now: Date = at(6, 0)) -> [Occurrence] {
    BackupChain.backups(for: sources, others: others, now: now)
}

/// The minutes after 07:00 that have a backup.
private func minutes(_ backups: [Occurrence]) -> [Int] {
    backups.map { Int($0.fireDate.timeIntervalSince(at(7, 0))) / 60 }
}

@Suite("Backup chain: which alarms exist (HS-09)")
struct BackupChainSlotTests {
    @Test func twentyNineSlotsFromOneMinuteAfterTheAlarm() {
        let slots = BackupChain.slots(alarmTime: at(7, 0))
        #expect(slots.count == 29)
        #expect(slots.first == at(7, 1))
        #expect(slots.last == at(7, 29))
        #expect(slots == (1...29).map { at(7, $0) })
    }

    @Test func aDSTChangeInsideTheWindowMovesNothing() {
        // New York springs forward at 02:00 on 2027-03-14.
        let ring = makeDate(ny, 2027, 3, 14, 1, 50)
        let slots = BackupChain.slots(alarmTime: ring)
        #expect(slots.map { $0.timeIntervalSince(ring) } == (1...29).map { Double($0) * 60 })
    }

    @Test func oneSourceGivesBackupsKeyedToTheAlarm() {
        let result = chain([source()])
        #expect(result.count == 29)
        #expect(result.allSatisfy { $0.kind == .backup && $0.originalFireDate == at(7, 0) && $0.alarmID == idA })
        #expect(minutes(chain([source()], now: at(7, 10, 30))) == Array(11...29))
    }

    @Test func aSlotCloseToAnotherBirdiAlarmIsLeftOut() {
        #expect(minutes(chain([source()], others: [at(7, 6)])) == (1...29).filter { $0 != 6 })
        #expect(minutes(chain([source()], others: [at(7, 5, 31)])) == (1...29).filter { $0 != 6 })
        #expect(chain([source()], others: [at(7, 5, 30)]).count == 29)
    }

    @Test func twoChainsShareOneAlarmAndTheEarlierAlarmOwnsIt() {
        let result = chain([source(idB, at: at(7, 10)), source()])
        #expect(Set(result.map(\.fireDate)).count == result.count)
        #expect(minutes(result) == Array(1...39))
        #expect(result.filter { $0.alarmID == idA }.count == 29)
        #expect(minutes(result.filter { $0.alarmID == idB }) == Array(30...39))
    }

    @Test func aCancelledSlotIsInNoChain() {
        let result = chain([source(cancelled: [at(7, 8)]), source(idB, at: at(7, 7))])
        #expect(!minutes(result).contains(8))
        #expect(minutes(result).contains(7))
        #expect(minutes(result).contains(9))
    }

    @Test func aFinishedChallengeWithACheckStartsAfterTheCheck() {
        #expect(minutes(chain([source(startAfter: at(7, 6))])) == Array(7...29))
    }

    @Test func activeChainsFirstThenTheNearestThreeInTotal() {
        let days = (22...26).map { source(at: at(7, 0, day: $0)) }
        let nearest = chain(days.reversed())
        #expect(nearest.count == 87)
        #expect(Set(nearest.map(\.originalFireDate)) == Set((22...24).map { at(7, 0, day: $0) }))

        let active = source(idB, at: at(7, 0, day: 26), active: true)
        let withActive = chain(days.dropLast() + [active])
        #expect(withActive.count == 87)
        #expect(
            Set(withActive.map(\.originalFireDate))
                == [at(7, 0, day: 22), at(7, 0, day: 23), at(7, 0, day: 26)])
    }

    @Test func aChainWithNothingLeftTakesNoPlace() {
        let days = (22...25).map { source(at: at(7, 0, day: $0)) }
        let result = chain(days, now: at(7, 30))
        #expect(Set(result.map(\.originalFireDate)) == Set((23...25).map { at(7, 0, day: $0) }))
    }

    @Test func noSourcesNoBackups() {
        #expect(chain([]).isEmpty)
        #expect(chain([], others: [at(7, 0)]).isEmpty)
    }

    @Test func theResultIsOrderedByTimeThenAlarm() {
        let result = chain([source(idB, at: at(7, 0, 30)), source()])
        let sorted = result.sorted {
            ($0.fireDate, $0.alarmID.uuidString) < ($1.fireDate, $1.alarmID.uuidString)
        }
        #expect(result == sorted)
    }

    @Test func aPastBackupIsNeitherDismissedNorUnanswered() {
        let backup = Occurrence(alarmID: idA, fireDate: at(7, 1), kind: .backup, originalFireDate: at(7, 0))
        let entry = ScheduledOccurrence(alarmKitID: UUID(), occurrence: backup)
        let spec = AlarmSpec(id: idA, hour: 7, minute: 0)
        func result(live: [LiveAlarm]) -> ReconcileResult {
            reconcile(
                scheduled: [entry], live: live, specs: [spec], now: at(7, 2), recordedPrimaries: [],
                resolvedWakeUpChecks: [])
        }
        let gone = result(live: [])
        #expect(gone.dismissed.isEmpty && gone.unansweredWakeUpChecks.isEmpty && gone.vanished.isEmpty)
        #expect(gone.oneTimeAlarmIDsToDisable.isEmpty)
        #expect(result(live: [LiveAlarm(id: entry.alarmKitID, state: .scheduled)]).protected == [entry])
    }

    @Test func anAlarmHasNoHeavySleeperUnlessItSaysSo() {
        #expect(!AlarmSpec().heavySleeperEnabled)
        #expect(AlarmSpec(heavySleeperEnabled: true).heavySleeperEnabled)
    }
}

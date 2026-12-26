import Foundation
import Testing
@testable import BirdiCore

// Fixed `now` values and explicit time zones throughout. Helpers live in OccurrenceTests.swift.

private func id(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

private func desired(
    _ specs: [AlarmSpec],
    now: Date,
    calendar: Calendar,
    policy: WindowPolicy = .standard,
    handled: HandledOccurrences = .none,
    checks: Bool = true
) -> [Occurrence] {
    desiredOccurrences(
        specs: specs, now: now, calendar: calendar, policy: policy, handled: handled, includeWakeUpChecks: checks
    )
}

private func scheduled(_ occurrences: [Occurrence]) -> [ScheduledOccurrence] {
    occurrences.map { ScheduledOccurrence(alarmKitID: UUID(), occurrence: $0) }
}

@Suite("Wake-Up Check timing")
struct WakeUpCheckTimingTests {
    @Test func fiveMinuteDelay() {
        let t = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let times = wakeUpCheckTimes(originalFire: t, delayMinutes: 5)
        #expect(times.notifyAt == t.addingTimeInterval(300))
        #expect(times.alarmAt == t.addingTimeInterval(360))
    }

    @Test func threeMinuteDelay() {
        let t = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let times = wakeUpCheckTimes(originalFire: t, delayMinutes: 3)
        #expect(times.notifyAt == t.addingTimeInterval(180))
        #expect(times.alarmAt == t.addingTimeInterval(240))
    }

    @Test func alarmIsAlwaysSixtySecondsAfterNotification() {
        let t = Date(timeIntervalSinceReferenceDate: 42)
        for delay in [-1, 0, 3, 5, 7, 10, 15, 60] {
            let times = wakeUpCheckTimes(originalFire: t, delayMinutes: delay)
            #expect(times.alarmAt.timeIntervalSince(times.notifyAt) == 60)
        }
    }

    @Test func delayOptionsAndNormalization() {
        #expect(WakeUpCheckTiming.delayOptions == [3, 5, 10, 15])
        #expect(WakeUpCheckTiming.defaultDelay == 5)
        for valid in [3, 5, 10, 15] {
            #expect(WakeUpCheckTiming.normalizedDelay(valid) == valid)
        }
        for invalid in [0, 7, 60, -1] {
            #expect(WakeUpCheckTiming.normalizedDelay(invalid) == 5)
        }
    }
}

@Suite("Desired occurrences")
struct DesiredOccurrencesTests {
    let ny = makeCalendar("America/New_York")
    var now: Date { makeDate(ny, 2026, 6, 1, 12) }

    @Test func twoAlarmsAtSameTimeGetOwnChecks() {
        let a = AlarmSpec(id: id(1), hour: 7, minute: 0, wakeUpCheckEnabled: true)
        let b = AlarmSpec(id: id(2), hour: 7, minute: 0, wakeUpCheckEnabled: true)
        let result = desired([a, b], now: now, calendar: ny)
        let primaries = result.filter { $0.kind == .primary }
        let checks = result.filter { $0.kind == .wakeUpCheck }
        #expect(primaries.count == 2)
        #expect(Set(primaries.map(\.alarmID)) == [id(1), id(2)])
        #expect(checks.count == 2)
        #expect(Set(checks.map(\.alarmID)) == [id(1), id(2)])
        let expected = makeDate(ny, 2026, 6, 2, 7, 6, 0)
        #expect(checks.allSatisfy { $0.fireDate == expected })
    }

    @Test func checkCarriesOriginalFireDate() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, wakeUpCheckEnabled: true, wakeUpCheckDelayMinutes: 10)
        let result = desired([spec], now: now, calendar: ny)
        #expect(result.count == 2)
        let primary = result[0], check = result[1]
        #expect(primary.kind == .primary && check.kind == .wakeUpCheck)
        #expect(check.originalFireDate == primary.fireDate)
        #expect(check.fireDate == primary.fireDate.addingTimeInterval(660))
    }

    @Test func checksOmittedWhenNotIncluded() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, wakeUpCheckEnabled: true)
        let result = desired([spec], now: now, calendar: ny, checks: false)
        #expect(result.count == 1 && result[0].kind == .primary)
    }

    @Test func checksOmittedWhenSpecDisabledThem() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, wakeUpCheckEnabled: false)
        let result = desired([spec], now: now, calendar: ny, checks: true)
        #expect(result.allSatisfy { $0.kind == .primary })
    }

    @Test func skippedOccurrenceRemovesPrimaryAndCheckOnly() {
        let skipped = makeDate(ny, 2026, 6, 3, 7)
        let spec = AlarmSpec(
            id: id(1), hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7],
            skippedOccurrence: skipped, wakeUpCheckEnabled: true
        )
        let result = desired([spec], now: now, calendar: ny)
        #expect(!result.contains { $0.fireDate == skipped })
        #expect(!result.contains { $0.originalFireDate == skipped })
        // Other days unaffected: 14 primaries minus the skipped one, each with a check.
        #expect(result.filter { $0.kind == .primary }.count == 13)
        #expect(result.filter { $0.kind == .wakeUpCheck }.count == 13)
        #expect(result.contains { $0.fireDate == makeDate(ny, 2026, 6, 2, 7) })
        #expect(result.contains { $0.fireDate == makeDate(ny, 2026, 6, 4, 7) })
    }

    @Test func dismissedEarlyKeepsCheckResolvedRemovesOnlyCheck() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, wakeUpCheckEnabled: true)
        let fire = makeDate(ny, 2026, 6, 2, 7)
        let ref = OccurrenceRef(alarmID: id(1), originalFireDate: fire)

        let early = desired(
            [spec], now: now, calendar: ny, handled: HandledOccurrences(dismissedEarly: [ref])
        )
        #expect(early.count == 1)
        #expect(early[0].kind == .wakeUpCheck && early[0].originalFireDate == fire)

        let resolved = desired(
            [spec], now: now, calendar: ny, handled: HandledOccurrences(resolvedWakeUpChecks: [ref])
        )
        #expect(resolved.count == 1)
        #expect(resolved[0].kind == .primary && resolved[0].fireDate == fire)
    }

    @Test func capKeepsNearestPrimariesAndChecksStayWithinCaps() {
        // 10 daily alarms, 14 days each: 140 candidate primaries.
        let specs = (1...10).map {
            AlarmSpec(
                id: id($0), hour: $0, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7], wakeUpCheckEnabled: true
            )
        }
        let uncapped = WindowPolicy(windowDays: 14, maxScheduledAlarms: 1000, maxWakeUpChecks: 0)
        let all = desired(specs, now: now, calendar: ny, policy: uncapped, checks: false)
        #expect(all.count == 140)

        let result = desired(specs, now: now, calendar: ny)
        let primaries = result.filter { $0.kind == .primary }
        let checks = result.filter { $0.kind == .wakeUpCheck }
        #expect(primaries.count == 64)
        #expect(primaries == Array(all.prefix(64)))
        #expect(checks.count <= WindowPolicy.standard.maxWakeUpChecks)
        #expect(result.count <= WindowPolicy.standard.maxScheduledAlarms)
        let keptDates = Set(primaries.map(\.fireDate))
        #expect(checks.allSatisfy { keptDates.contains($0.originalFireDate) })
    }

    @Test func totalCapLeavesRoomForChecksAfterPrimaries() {
        // 3 daily alarms: 42 primaries, 42 candidate checks. Room for 64 - 42 = 22 checks.
        let specs = (1...3).map {
            AlarmSpec(
                id: id($0), hour: $0, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7], wakeUpCheckEnabled: true
            )
        }
        let result = desired(specs, now: now, calendar: ny)
        let primaries = result.filter { $0.kind == .primary }
        let checks = result.filter { $0.kind == .wakeUpCheck }
        #expect(primaries.count == 42)
        #expect(checks.count == 22)
        #expect(result.count == 64)
        // Nearest checks win: they follow the 22 nearest primaries.
        let nearest = Set(primaries.prefix(22).map(\.fireDate))
        #expect(checks.allSatisfy { nearest.contains($0.originalFireDate) })
    }

    @Test func maxWakeUpChecksIsHonoured() {
        let specs = (1...2).map {
            AlarmSpec(
                id: id($0), hour: $0, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7], wakeUpCheckEnabled: true
            )
        }
        let policy = WindowPolicy(windowDays: 14, maxScheduledAlarms: 64, maxWakeUpChecks: 5)
        let result = desired(specs, now: now, calendar: ny, policy: policy)
        #expect(result.filter { $0.kind == .wakeUpCheck }.count == 5)
        #expect(result.filter { $0.kind == .primary }.count == 28)
    }

    @Test func outputIsSortedWithStableTieBreaks() {
        let a = AlarmSpec(id: id(2), hour: 7, minute: 0, wakeUpCheckEnabled: true)
        let b = AlarmSpec(id: id(1), hour: 7, minute: 0, wakeUpCheckEnabled: true)
        let result = desired([a, b], now: now, calendar: ny)
        let sorted = result.sorted {
            if $0.fireDate != $1.fireDate { return $0.fireDate < $1.fireDate }
            if $0.alarmID.uuidString != $1.alarmID.uuidString { return $0.alarmID.uuidString < $1.alarmID.uuidString }
            return $0.kind.rawValue < $1.kind.rawValue
        }
        #expect(result == sorted)
        #expect(result.prefix(2).map(\.alarmID) == [id(1), id(2)])
        // Same input in the other order gives the same output.
        #expect(desired([b, a], now: now, calendar: ny) == result)
    }

    @Test func eachCheckSortsAfterItsOwnPrimary() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7], wakeUpCheckEnabled: true)
        let result = desired([spec], now: now, calendar: ny)
        for check in result where check.kind == .wakeUpCheck {
            let primaryIndex = result.firstIndex { $0.kind == .primary && $0.fireDate == check.originalFireDate }!
            let checkIndex = result.firstIndex(of: check)!
            #expect(primaryIndex < checkIndex)
        }
    }

    @Test func noEnabledAlarmsYieldsEmpty() {
        #expect(desired([], now: now, calendar: ny).isEmpty)
        let off = AlarmSpec(id: id(1), hour: 7, minute: 0, repeatDays: [2], isEnabled: false, wakeUpCheckEnabled: true)
        #expect(desired([off], now: now, calendar: ny).isEmpty)
    }
}

@Suite("Resync plan")
struct ResyncPlanTests {
    let ny = makeCalendar("America/New_York")
    let la = makeCalendar("America/Los_Angeles")
    var now: Date { makeDate(ny, 2026, 6, 1, 12) }

    @Test func identicalSetsGiveEmptyPlan() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, repeatDays: [2, 3, 4, 5, 6], wakeUpCheckEnabled: true)
        let want = desired([spec], now: now, calendar: ny)
        let have = scheduled(want)
        let plan = resyncPlan(desired: want, scheduled: have)
        #expect(plan.toCancel.isEmpty && plan.toSchedule.isEmpty)
        #expect(plan.unchanged.count == have.count)
    }

    @Test func staleEntryIsCancelledAndMissingOneIsScheduled() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7])
        let want = desired([spec], now: now, calendar: ny)
        var have = scheduled(want)
        let removed = have.removeFirst()
        let stale = ScheduledOccurrence(
            alarmKitID: UUID(),
            occurrence: Occurrence(
                alarmID: id(9), fireDate: makeDate(ny, 2026, 6, 2, 9), kind: .primary,
                originalFireDate: makeDate(ny, 2026, 6, 2, 9)
            )
        )
        have.append(stale)

        let plan = resyncPlan(desired: want, scheduled: have)
        #expect(plan.toCancel == [stale])
        #expect(plan.toSchedule == [removed.occurrence])
        #expect(plan.unchanged.count == want.count - 1)
    }

    @Test func timeZoneChangeCancelsAndReschedulesAffectedOccurrence() {
        // One-time alarm, 7:00 wall clock. New York 7:00 and Los Angeles 7:00 are different instants.
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, repeatDays: [])
        let inNY = desired([spec], now: now, calendar: ny)
        let inLA = desired([spec], now: now, calendar: la)
        #expect(inNY.count == 1 && inLA.count == 1)
        #expect(inNY[0].fireDate != inLA[0].fireDate)

        let plan = resyncPlan(desired: inLA, scheduled: scheduled(inNY))
        #expect(plan.toCancel.count == 1 && plan.toCancel[0].occurrence == inNY[0])
        #expect(plan.toSchedule == inLA)
        #expect(plan.unchanged.isEmpty)
    }

    @Test func timeZoneChangeOnDailyAlarmReplacesEveryOccurrence() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7])
        let inNY = desired([spec], now: now, calendar: ny)
        let inLA = desired([spec], now: now, calendar: la)
        let plan = resyncPlan(desired: inLA, scheduled: scheduled(inNY))
        #expect(plan.toCancel.count == inNY.count)
        #expect(plan.toSchedule.count == inLA.count)
        #expect(plan.unchanged.isEmpty)
    }

    @Test func sameTimeAlarmsNeverCollideInTheKey() {
        let a = AlarmSpec(id: id(1), hour: 7, minute: 0)
        let b = AlarmSpec(id: id(2), hour: 7, minute: 0)
        let want = desired([a, b], now: now, calendar: ny, checks: false)
        #expect(want.count == 2)
        #expect(want[0].fireDate == want[1].fireDate)
        #expect(want[0].key != want[1].key)
        let plan = resyncPlan(desired: want, scheduled: scheduled(want))
        #expect(plan.unchanged.count == 2 && plan.toCancel.isEmpty && plan.toSchedule.isEmpty)
    }

    @Test func primaryAndCheckAtSameInstantAreDistinctKeys() {
        let date = makeDate(ny, 2026, 6, 2, 7)
        let primary = Occurrence(alarmID: id(1), fireDate: date, kind: .primary, originalFireDate: date)
        let check = Occurrence(alarmID: id(1), fireDate: date, kind: .wakeUpCheck, originalFireDate: date)
        #expect(primary.key != check.key)
    }

    @Test func duplicateScheduledEntriesKeepFirstAndCancelRest() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0)
        let want = desired([spec], now: now, calendar: ny, checks: false)
        let first = ScheduledOccurrence(alarmKitID: id(100), occurrence: want[0])
        let second = ScheduledOccurrence(alarmKitID: id(101), occurrence: want[0])
        let plan = resyncPlan(desired: want, scheduled: [first, second])
        #expect(plan.unchanged == [first])
        #expect(plan.toCancel == [second])
        #expect(plan.toSchedule.isEmpty)
    }

    @Test func noEnabledSpecsCancelsEverything() {
        let spec = AlarmSpec(id: id(1), hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7], wakeUpCheckEnabled: true)
        let have = scheduled(desired([spec], now: now, calendar: ny))
        let wantNothing = desired([], now: now, calendar: ny)
        #expect(wantNothing.isEmpty)
        let plan = resyncPlan(desired: wantNothing, scheduled: have)
        #expect(plan.toCancel.count == have.count)
        #expect(plan.toSchedule.isEmpty && plan.unchanged.isEmpty)
    }

    @Test func planIsDeterministicAndSorted() {
        let specs = [
            AlarmSpec(id: id(2), hour: 7, minute: 0, repeatDays: [1, 2, 3, 4, 5, 6, 7]),
            AlarmSpec(id: id(1), hour: 6, minute: 30, repeatDays: [1, 2, 3, 4, 5, 6, 7]),
        ]
        let want = desired(specs, now: now, calendar: ny)
        let plan = resyncPlan(desired: want.reversed(), scheduled: [])
        #expect(plan.toSchedule == want)
        let again = resyncPlan(desired: want, scheduled: [])
        #expect(plan == again)
    }
}

@Suite("ScheduledOccurrence storage")
struct ScheduledOccurrenceCodingTests {
    @Test func jsonRoundTripIsLossless() throws {
        let fire = Date(timeIntervalSinceReferenceDate: 786_000_000.125)
        let primary = Occurrence(alarmID: id(1), fireDate: fire, kind: .primary, originalFireDate: fire)
        let check = Occurrence(
            alarmID: id(1), fireDate: fire.addingTimeInterval(360), kind: .wakeUpCheck, originalFireDate: fire
        )
        let entries = [
            ScheduledOccurrence(alarmKitID: UUID(), occurrence: primary),
            ScheduledOccurrence(alarmKitID: UUID(), occurrence: check),
        ]
        let data = try JSONEncoder().encode(entries)
        let decoded = try JSONDecoder().decode([ScheduledOccurrence].self, from: data)
        #expect(decoded == entries)
    }

    @Test func dictionaryStoreRoundTrips() throws {
        let fire = Date(timeIntervalSinceReferenceDate: 786_000_000)
        let occurrence = Occurrence(alarmID: id(1), fireDate: fire, kind: .primary, originalFireDate: fire)
        let store: [UUID: [ScheduledOccurrence]] = [
            id(1): [ScheduledOccurrence(alarmKitID: UUID(), occurrence: occurrence)]
        ]
        let data = try JSONEncoder().encode(store)
        let decoded = try JSONDecoder().decode([UUID: [ScheduledOccurrence]].self, from: data)
        #expect(decoded == store)
    }
}

@Suite("Resync plan: signatures reach scheduled alarms")
struct ResyncSignatureTests {
    let ny = makeCalendar("America/New_York")
    var now: Date { makeDate(ny, 2026, 6, 1, 12) }
    var ring: Date { makeDate(ny, 2026, 6, 2, 7) }

    private func occurrence(_ n: Int, _ kind: OccurrenceKind = .primary, after: TimeInterval = 0) -> Occurrence {
        Occurrence(alarmID: id(n), fireDate: ring.addingTimeInterval(after), kind: kind, originalFireDate: ring)
    }

    private func entry(_ occurrence: Occurrence, _ signature: String?) -> ScheduledOccurrence {
        ScheduledOccurrence(alarmKitID: UUID(), occurrence: occurrence, signature: signature)
    }

    private func signature(
        label: String = "Work", tone: String = "crisp_chime", sunrise: Int? = 20, challenge: Bool = false
    ) -> String {
        alarmSignature(label: label, toneID: tone, sunriseMinutes: sunrise, hasChallenge: challenge)
    }

    @Test func theSameSignatureIsUnchangedAndAnotherOneIsReplaced() {
        let want = occurrence(1)
        let wanted = signature()
        for old in [signature(label: "Old"), nil] {
            let have = entry(want, old)
            let plan = resyncPlan(desired: [want], scheduled: [have], signatures: [want.key: wanted], now: now)
            #expect(plan.toReplace == [have])
            #expect(plan.toCancel.isEmpty && plan.toSchedule.isEmpty && plan.unchanged.isEmpty)
        }
        let same = entry(want, wanted)
        let plan = resyncPlan(desired: [want], scheduled: [same], signatures: [want.key: wanted], now: now)
        #expect(plan.unchanged == [same])
        #expect(plan.toReplace.isEmpty)
    }

    @Test func anAlarmDueWithinTwoMinutesIsNeverReplaced() {
        let want = occurrence(1)
        let have = entry(want, nil)
        func plan(secondsBefore: TimeInterval) -> ResyncPlan {
            resyncPlan(
                desired: [want], scheduled: [have], signatures: [want.key: signature()],
                now: ring.addingTimeInterval(-secondsBefore))
        }
        #expect(plan(secondsBefore: 120).unchanged == [have])
        #expect(plan(secondsBefore: 120).toReplace.isEmpty)
        #expect(plan(secondsBefore: 121).toReplace == [have])
    }

    @Test func withoutSignaturesNothingIsReplaced() {
        let want = occurrence(1)
        let have = entry(want, nil)
        let plan = resyncPlan(desired: [want], scheduled: [have])
        #expect(plan.unchanged == [have])
        #expect(plan.toReplace.isEmpty)
    }

    @Test func everyAlarmAndCheckIsScheduledBeforeTheFirstBackup() {
        let want = [
            occurrence(1, .backup, after: 60), occurrence(2, after: 3600), occurrence(1),
            occurrence(1, .wakeUpCheck, after: 360), occurrence(2, .backup, after: 60),
        ]
        let plan = resyncPlan(desired: want, scheduled: [])
        #expect(plan.toSchedule == [want[2], want[3], want[1], want[0], want[4]])
    }

    @Test func anEntryStoredWithoutASignatureStillDecodes() throws {
        let stored = entry(occurrence(1), nil)
        let data = try JSONEncoder().encode([stored])
        #expect(!String(decoding: data, as: UTF8.self).contains("signature"))
        #expect(try JSONDecoder().decode([ScheduledOccurrence].self, from: data) == [stored])
    }

    @Test func everyInputChangesTheSignature() {
        let all = [
            signature(), signature(label: "Gym"), signature(tone: "other"), signature(sunrise: 30),
            signature(sunrise: nil), signature(challenge: true),
            signature(label: "Work\",\"crisp_chime", tone: "20"),
        ]
        #expect(Set(all).count == all.count)
        #expect(signature() == signature())
        #expect(signature().hasPrefix("[\"2\""))
    }

    @Test func wasScheduledWithChallengeComesFromTheKindAndTheSignature() {
        #expect(entry(occurrence(1, .backup), nil).wasScheduledWithChallenge)
        for kind in [OccurrenceKind.primary, .wakeUpCheck] {
            #expect(entry(occurrence(1, kind), signature(challenge: true)).wasScheduledWithChallenge)
            #expect(!entry(occurrence(1, kind), signature()).wasScheduledWithChallenge)
            #expect(!entry(occurrence(1, kind), nil).wasScheduledWithChallenge)
            #expect(!entry(occurrence(1, kind), "not a signature").wasScheduledWithChallenge)
            #expect(!entry(occurrence(1, kind), "[\"9\",\"1\"]").wasScheduledWithChallenge)
        }
    }

    @Test func theDraftCarriesHeavySleeperIntoTheSpec() {
        var draft = AlarmDraft()
        #expect(!draft.spec(id: id(1), skippedOccurrence: nil).heavySleeperEnabled)
        draft.heavySleeper.isEnabled = true
        #expect(draft.spec(id: id(1), skippedOccurrence: nil).heavySleeperEnabled)
    }
}

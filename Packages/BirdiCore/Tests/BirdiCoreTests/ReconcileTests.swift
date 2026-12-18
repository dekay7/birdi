import Foundation
import Testing
@testable import BirdiCore

// Fixed dates and an explicit America/New_York calendar throughout. Helpers live in OccurrenceTests.swift.
// 2026-12-22 is a Tuesday. `now` is Tuesday 07:05, five minutes after the 07:00 primary.

private let ny = makeCalendar("America/New_York")
private let now = makeDate(ny, 2026, 12, 22, 7, 5)

private func id(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

private func primary(_ alarm: UUID, _ date: Date) -> Occurrence {
    Occurrence(alarmID: alarm, fireDate: date, kind: .primary, originalFireDate: date)
}

private func check(_ alarm: UUID, original: Date, delayMinutes: Int = 5) -> Occurrence {
    let times = wakeUpCheckTimes(originalFire: original, delayMinutes: delayMinutes)
    return Occurrence(alarmID: alarm, fireDate: times.alarmAt, kind: .wakeUpCheck, originalFireDate: original)
}

private func entry(_ occurrence: Occurrence, kit: Int) -> ScheduledOccurrence {
    ScheduledOccurrence(alarmKitID: id(1000 + kit), occurrence: occurrence)
}

private func live(_ kit: Int, _ state: LiveAlarmState) -> LiveAlarm {
    LiveAlarm(id: id(1000 + kit), state: state)
}

private func run(
    scheduled: [ScheduledOccurrence],
    live: [LiveAlarm] = [],
    specs: [AlarmSpec],
    recordedPrimaries: Set<OccurrenceRef> = [],
    resolvedWakeUpChecks: Set<OccurrenceRef> = []
) -> ReconcileResult {
    reconcile(
        scheduled: scheduled,
        live: live,
        specs: specs,
        now: now,
        recordedPrimaries: recordedPrimaries,
        resolvedWakeUpChecks: resolvedWakeUpChecks
    )
}

private let repeating = AlarmSpec(id: id(1), hour: 7, minute: 0, repeatDays: [2, 3, 4, 5, 6], wakeUpCheckEnabled: true)
private let oneTime = AlarmSpec(id: id(2), hour: 7, minute: 0, repeatDays: [])

private let past = makeDate(ny, 2026, 12, 22, 7)
// A primary at 06:50 has its Wake-Up Check at 06:55:30, which is before `now` (07:05).
private let earlierPrimary = makeDate(ny, 2026, 12, 22, 6, 50)
private let future = makeDate(ny, 2026, 12, 23, 7)

@Suite("Reconcile live AlarmKit state (ACT-03, SCHED-05)")
struct ReconcileTests {
    @Test func emptyInputGivesEmptyResult() {
        let result = run(scheduled: [], specs: [repeating])
        #expect(result == ReconcileResult(
            future: [], protected: [], dismissed: [], unansweredWakeUpChecks: [], vanished: [],
            oneTimeAlarmIDsToDisable: []
        ))
    }

    @Test func gonePastPrimaryIsDismissed() {
        let e = entry(primary(repeating.id, past), kit: 1)
        let result = run(scheduled: [e], specs: [repeating])
        #expect(result.dismissed == [e])
        #expect(result.future.isEmpty && result.protected.isEmpty && result.vanished.isEmpty)
    }

    @Test func recordedPrimaryIsNotDismissedAgain() {
        // Dedupe across replays: the ref is already recorded, so it is not reported twice.
        let occurrence = primary(repeating.id, past)
        let e = entry(occurrence, kit: 1)
        let result = run(scheduled: [e], specs: [repeating], recordedPrimaries: [occurrence.ref])
        #expect(result.dismissed.isEmpty)
        #expect(result.protected.isEmpty && result.future.isEmpty && result.vanished.isEmpty)
    }

    @Test func alertingEntryIsProtectedNeverFutureOrDismissed() {
        let e = entry(primary(repeating.id, past), kit: 1)
        let result = run(scheduled: [e], live: [live(1, .alerting)], specs: [repeating])
        #expect(result.protected == [e])
        #expect(result.future.isEmpty && result.dismissed.isEmpty && result.vanished.isEmpty)
    }

    @Test func alertingEntryIsProtectedEvenWhenRecordedAndEvenIfNotYetDue() {
        let early = primary(repeating.id, future)
        let e = entry(early, kit: 1)
        let result = run(scheduled: [e], live: [live(1, .alerting)], specs: [repeating], recordedPrimaries: [early.ref])
        #expect(result.protected == [e])
        #expect(result.future.isEmpty)
    }

    @Test func lateFiringEntryIsProtected() {
        // Past its fire time but still scheduled in AlarmKit (late firing).
        let e = entry(primary(repeating.id, past), kit: 1)
        let result = run(scheduled: [e], live: [live(1, .scheduled)], specs: [repeating])
        #expect(result.protected == [e])
        #expect(result.future.isEmpty && result.dismissed.isEmpty)
    }

    @Test func liveFutureEntryIsFuture() {
        let e = entry(primary(repeating.id, future), kit: 1)
        let result = run(scheduled: [e], live: [live(1, .scheduled)], specs: [repeating])
        #expect(result.future == [e])
        #expect(result.protected.isEmpty && result.vanished.isEmpty)
    }

    @Test func liveFutureEntryInOtherStateIsStillFuture() {
        let e = entry(primary(repeating.id, future), kit: 1)
        let result = run(scheduled: [e], live: [live(1, .other)], specs: [repeating])
        #expect(result.future == [e])
    }

    @Test func missingFutureEntryIsVanished() {
        let e = entry(primary(repeating.id, future), kit: 1)
        let result = run(scheduled: [e], live: [], specs: [repeating])
        #expect(result.vanished == [e])
        #expect(result.future.isEmpty && result.dismissed.isEmpty)
    }

    @Test func goneWakeUpCheckIsUnansweredUnlessResolved() {
        let c = check(repeating.id, original: earlierPrimary)
        let e = entry(c, kit: 1)
        let unanswered = run(scheduled: [e], specs: [repeating])
        #expect(unanswered.unansweredWakeUpChecks == [e])
        #expect(unanswered.dismissed.isEmpty)

        // Its fire time must already be past for this case.
        #expect(c.fireDate <= now)

        let resolved = run(scheduled: [e], specs: [repeating], resolvedWakeUpChecks: [c.ref])
        #expect(resolved.unansweredWakeUpChecks.isEmpty)
        #expect(resolved.dismissed.isEmpty && resolved.protected.isEmpty && resolved.vanished.isEmpty)
    }

    @Test func wakeUpChecksNeverCountAsDismissedPrimaries() {
        let c = check(repeating.id, original: earlierPrimary)
        let e = entry(c, kit: 1)
        // A recorded primary with the same ref must not affect a check entry.
        let result = run(
            scheduled: [e], specs: [repeating], recordedPrimaries: [OccurrenceRef(alarmID: repeating.id, originalFireDate: earlierPrimary)]
        )
        #expect(result.unansweredWakeUpChecks == [e])
    }

    @Test func oneTimeAlarmThatRangIsFlaggedForDisabling() {
        let fired = entry(primary(oneTime.id, past), kit: 1)
        let gone = run(scheduled: [fired], specs: [oneTime, repeating])
        #expect(gone.oneTimeAlarmIDsToDisable == [oneTime.id])

        let alerting = run(scheduled: [fired], live: [live(1, .alerting)], specs: [oneTime, repeating])
        #expect(alerting.oneTimeAlarmIDsToDisable == [oneTime.id])
        #expect(alerting.protected == [fired])
    }

    @Test func oneTimeAlarmStillInTheFutureIsNotDisabled() {
        let e = entry(primary(oneTime.id, future), kit: 1)
        let result = run(scheduled: [e], live: [live(1, .scheduled)], specs: [oneTime])
        #expect(result.oneTimeAlarmIDsToDisable.isEmpty)
    }

    @Test func repeatingAlarmIsNeverFlaggedForDisabling() {
        let e = entry(primary(repeating.id, past), kit: 1)
        let gone = run(scheduled: [e], specs: [repeating])
        #expect(gone.oneTimeAlarmIDsToDisable.isEmpty)
        let alerting = run(scheduled: [e], live: [live(1, .alerting)], specs: [repeating])
        #expect(alerting.oneTimeAlarmIDsToDisable.isEmpty)
    }

    @Test func oneTimeFlagStaysSetAfterTheDismissalWasRecorded() {
        // Replays must keep reporting the disable so a crash between record and disable heals.
        let occurrence = primary(oneTime.id, past)
        let result = run(scheduled: [entry(occurrence, kit: 1)], specs: [oneTime], recordedPrimaries: [occurrence.ref])
        #expect(result.dismissed.isEmpty)
        #expect(result.oneTimeAlarmIDsToDisable == [oneTime.id])
    }

    @Test func unknownSpecIsNeverFlagged() {
        let e = entry(primary(id(99), past), kit: 1)
        #expect(run(scheduled: [e], specs: [repeating]).oneTimeAlarmIDsToDisable.isEmpty)
    }

    @Test func everyArrayIsSortedByFireDateThenAlarmID() {
        let a = id(1)
        let b = id(2)
        let day1 = makeDate(ny, 2026, 12, 23, 7)
        let day2 = makeDate(ny, 2026, 12, 24, 7)
        let entries = [
            entry(primary(b, day2), kit: 1),
            entry(primary(b, day1), kit: 2),
            entry(primary(a, day2), kit: 3),
            entry(primary(a, day1), kit: 4),
        ]
        let liveSet = [live(1, .scheduled), live(2, .scheduled), live(3, .scheduled), live(4, .scheduled)]
        let result = run(scheduled: entries, live: liveSet, specs: [repeating])
        #expect(result.future.map(\.occurrence.fireDate) == [day1, day1, day2, day2])
        #expect(result.future.map(\.occurrence.alarmID) == [a, b, a, b])

        let vanished = run(scheduled: entries, live: [], specs: [repeating])
        #expect(vanished.vanished.map(\.occurrence.alarmID) == [a, b, a, b])
    }
}

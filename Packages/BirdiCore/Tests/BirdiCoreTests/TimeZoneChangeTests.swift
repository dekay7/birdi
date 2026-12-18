import Foundation
import Testing
@testable import BirdiCore

// Fixed zones and en_US throughout. Nothing here reads Date() or TimeZone.current.

@Suite("Time zone change (SCHED-03)")
struct TimeZoneChangeTests {
    private let ny = makeCalendar("America/New_York")
    private let berlin = makeCalendar("Europe/Berlin")
    private let toronto = makeCalendar("America/Toronto")
    private let kolkata = makeCalendar("Asia/Kolkata")
    private let auckland = makeCalendar("Pacific/Auckland")
    private let enUS = Locale(identifier: "en_US")

    /// Newer ICU data separates the time from AM or PM with a narrow no-break space. Fold every such
    /// space to a plain one so the same expectation holds on Linux and on Apple platforms.
    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    private func oneTime(hour: Int, minute: Int, id: UUID = UUID(), enabled: Bool = true) -> AlarmSpec {
        AlarmSpec(id: id, hour: hour, minute: minute, repeatDays: [], isEnabled: enabled)
    }

    private func daily(hour: Int, minute: Int, id: UUID = UUID()) -> AlarmSpec {
        AlarmSpec(id: id, hour: hour, minute: minute, repeatDays: [1, 2, 3, 4, 5, 6, 7])
    }

    private func changes(
        _ specs: [AlarmSpec],
        labels: [UUID: String] = [:],
        now: Date,
        from old: Calendar,
        to new: Calendar,
        handled: HandledOccurrences = .none
    ) -> [TimeZoneRingChange] {
        timeZoneRingChanges(
            specs: specs, labels: labels, now: now, oldCalendar: old, newCalendar: new, handled: handled
        )
    }

    // MARK: Detection

    @Test func aOneTimeAlarmWhoseTimePassedMovesToTomorrow() {
        // New York 09:00, alarm 09:10. In Berlin it is 15:00, so 09:10 has passed and the ring is tomorrow.
        let alarm = oneTime(hour: 9, minute: 10)
        let now = makeDate(ny, 2026, 12, 21, 9, 0)

        let result = changes([alarm], now: now, from: ny, to: berlin)

        #expect(result.count == 1)
        #expect(result.first?.alarmID == alarm.id)
        #expect(result.first?.oldRing == makeDate(ny, 2026, 12, 21, 9, 10))
        #expect(result.first?.newRing == makeDate(berlin, 2026, 12, 22, 9, 10))
    }

    @Test func theOtherDirectionMovesTheRingToAnEarlierDay() {
        // Berlin 12:00 (New York 06:00), alarm 07:00. In Berlin the ring is tomorrow, in New York it is today.
        let alarm = oneTime(hour: 7, minute: 0)
        let now = makeDate(berlin, 2026, 12, 21, 12, 0)

        let result = changes([alarm], now: now, from: berlin, to: ny)

        #expect(result.count == 1)
        #expect(result.first?.oldRing == makeDate(berlin, 2026, 12, 22, 7, 0))
        #expect(result.first?.newRing == makeDate(ny, 2026, 12, 21, 7, 0))
        #expect(result.first!.newRing < result.first!.oldRing)
    }

    @Test func aRingThatOnlyShiftsWithinTheSameCalendarDayIsNotListed() {
        // Old Berlin Monday 01:00, new New York Sunday 19:00, daily 07:00. Both next rings are on Monday
        // by the local calendar, in different absolute moments.
        let alarm = daily(hour: 7, minute: 0)
        let now = makeDate(berlin, 2026, 12, 21, 1, 0)

        let result = changes([alarm], now: now, from: berlin, to: ny)

        #expect(result.isEmpty)
        // The two rings really are different moments, so it is the calendar day that keeps it out.
        #expect(makeDate(berlin, 2026, 12, 21, 7, 0) != makeDate(ny, 2026, 12, 21, 7, 0))
    }

    @Test func aHalfHourZoneGivesTheRightShiftedMoments() {
        // New York Monday 12:00 is 22:30 in Kolkata. A 22:00 alarm rings tonight in New York and tomorrow
        // night in Kolkata.
        let alarm = oneTime(hour: 22, minute: 0)
        let now = makeDate(ny, 2026, 12, 21, 12, 0)

        let result = changes([alarm], now: now, from: ny, to: kolkata)

        #expect(result.count == 1)
        #expect(result.first?.oldRing == makeDate(ny, 2026, 12, 21, 22, 0))
        #expect(result.first?.newRing == makeDate(kolkata, 2026, 12, 22, 22, 0))
        // 22:00 in Kolkata (UTC+5:30) is 16:30 UTC.
        #expect(result.first?.newRing == makeDate(makeCalendar("UTC"), 2026, 12, 22, 16, 30))
    }

    @Test func theSameZoneOrEqualOffsetsListNothing() {
        let alarm = oneTime(hour: 9, minute: 10)
        let now = makeDate(ny, 2026, 12, 21, 9, 0)

        #expect(changes([alarm], now: now, from: ny, to: ny).isEmpty)
        // New York and Toronto have the same offset in winter, so the identifiers differ but no ring moves.
        #expect(changes([alarm], now: now, from: ny, to: toronto).isEmpty)
    }

    @Test func disabledAlarmsAndAlarmsWithNoRingAreNotListed() {
        let now = makeDate(ny, 2026, 12, 21, 9, 0)
        let disabled = oneTime(hour: 9, minute: 10, enabled: false)
        // Only an out-of-range weekday, so the alarm has no ring in the window.
        let noRing = AlarmSpec(hour: 9, minute: 10, repeatDays: [9])

        #expect(changes([disabled, noRing], now: now, from: ny, to: berlin).isEmpty)
        #expect(changes([], now: now, from: ny, to: berlin).isEmpty)
    }

    @Test func aPrimaryDismissedEarlyIsSkippedInBothZones() {
        // Daily 07:00. New York Monday 12:00 is Tuesday 06:00 in Auckland.
        let alarm = daily(hour: 7, minute: 0)
        let now = makeDate(ny, 2026, 12, 21, 12, 0)
        let oldTuesday = makeDate(ny, 2026, 12, 22, 7, 0)
        let newTuesday = makeDate(auckland, 2026, 12, 22, 7, 0)

        // Nothing dismissed: both next rings are on Tuesday, so nothing is listed.
        #expect(changes([alarm], now: now, from: ny, to: auckland).isEmpty)

        // Tuesday in New York dismissed: the old next ring is Wednesday, the new one is still Tuesday.
        let oldDismissed = HandledOccurrences(
            dismissedEarly: [OccurrenceRef(alarmID: alarm.id, originalFireDate: oldTuesday)]
        )
        let result = changes([alarm], now: now, from: ny, to: auckland, handled: oldDismissed)
        #expect(result.count == 1)
        #expect(result.first?.oldRing == makeDate(ny, 2026, 12, 23, 7, 0))
        #expect(result.first?.newRing == newTuesday)

        // Tuesday in Auckland dismissed too: both next rings are Wednesday again.
        let bothDismissed = HandledOccurrences(
            dismissedEarly: [
                OccurrenceRef(alarmID: alarm.id, originalFireDate: oldTuesday),
                OccurrenceRef(alarmID: alarm.id, originalFireDate: newTuesday),
            ]
        )
        #expect(changes([alarm], now: now, from: ny, to: auckland, handled: bothDismissed).isEmpty)
    }

    @Test func aSkippedOccurrenceIsNotTheNextRing() {
        // The skip names Tuesday 07:00 in New York. In Auckland that instant is a different wall-clock time,
        // so Auckland's Tuesday 07:00 is not skipped (the stored skip is an absolute instant).
        var alarm = daily(hour: 7, minute: 0)
        let now = makeDate(ny, 2026, 12, 21, 12, 0)
        alarm.skippedOccurrence = makeDate(ny, 2026, 12, 22, 7, 0)

        let result = changes([alarm], now: now, from: ny, to: auckland)

        #expect(result.count == 1)
        #expect(result.first?.oldRing == makeDate(ny, 2026, 12, 23, 7, 0))
        #expect(result.first?.newRing == makeDate(auckland, 2026, 12, 22, 7, 0))
    }

    @Test func twoAlarmsAtTheSameTimeAreOrderedByNewRingThenAlarmIDAndKeepTheirLabels() {
        let low = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let high = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let later = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
        let now = makeDate(ny, 2026, 12, 21, 9, 0)
        // Passed to the function with the larger ID first, and the 09:30 alarm (rings later) lowest of all.
        let specs = [oneTime(hour: 9, minute: 10, id: high), oneTime(hour: 9, minute: 30, id: later), oneTime(hour: 9, minute: 10, id: low)]
        let labels = [low: "Gym", high: "Flight", later: "Late"]

        let result = changes(specs, labels: labels, now: now, from: ny, to: berlin)

        #expect(result.map(\.alarmID) == [low, high, later])
        #expect(result.map(\.label) == ["Gym", "Flight", "Late"])
    }

    @Test func anAlarmWithNoStoredLabelHasAnEmptyLabel() {
        let alarm = oneTime(hour: 9, minute: 10)
        let result = changes([alarm], now: makeDate(ny, 2026, 12, 21, 9, 0), from: ny, to: berlin)
        #expect(result.first?.label == "")
    }

    // MARK: Notice

    private func sampleChange(label: String = "", id: UUID = UUID()) -> TimeZoneRingChange {
        TimeZoneRingChange(
            alarmID: id,
            label: label,
            oldRing: makeDate(ny, 2026, 12, 21, 9, 10),
            newRing: makeDate(berlin, 2026, 12, 22, 9, 10)
        )
    }

    private func notice(_ changes: [TimeZoneRingChange]) -> TimeZoneChangeNotice {
        TimeZoneChangeNotice(
            detectedAt: Date(timeIntervalSince1970: 1_800_000_000),
            oldZoneIdentifier: "America/New_York",
            newZoneIdentifier: "Europe/Berlin",
            changes: changes
        )
    }

    @Test func makeReturnsNilForNoChangesAndANoticeOtherwise() {
        let detectedAt = Date(timeIntervalSince1970: 1_800_000_000.9)
        #expect(
            TimeZoneChangeNotice.make(
                changes: [], detectedAt: detectedAt, oldZoneIdentifier: "A/B", newZoneIdentifier: "C/D"
            ) == nil
        )

        let made = TimeZoneChangeNotice.make(
            changes: [sampleChange()], detectedAt: detectedAt,
            oldZoneIdentifier: "America/New_York", newZoneIdentifier: "Europe/Berlin"
        )
        #expect(made?.id == "1800000000.America/New_York.Europe/Berlin")
        #expect(made?.changes.count == 1)
    }

    @Test func activeKeepsAChangeUntilExactlyItsNewRing() {
        let early = TimeZoneRingChange(
            alarmID: UUID(), label: "A", oldRing: Date(timeIntervalSince1970: 100), newRing: Date(timeIntervalSince1970: 1_000)
        )
        let late = TimeZoneRingChange(
            alarmID: UUID(), label: "B", oldRing: Date(timeIntervalSince1970: 100), newRing: Date(timeIntervalSince1970: 2_000)
        )
        let value = notice([early, late])

        #expect(value.active(at: Date(timeIntervalSince1970: 999))?.changes == [early, late])
        #expect(value.active(at: Date(timeIntervalSince1970: 1_000))?.changes == [late], "dropped at exactly newRing")
        #expect(value.active(at: Date(timeIntervalSince1970: 1_999))?.changes == [late])
        #expect(value.active(at: Date(timeIntervalSince1970: 2_000)) == nil)
        #expect(value.active(at: Date(timeIntervalSince1970: 5_000)) == nil)
    }

    @Test func aNoticeRoundTripsThroughJSON() throws {
        let value = notice([sampleChange(label: "Gym"), sampleChange()])

        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(TimeZoneChangeNotice.self, from: data)

        #expect(decoded == value)
        #expect(decoded.id == value.id)
    }

    // MARK: Text

    @Test func theHeadlineNamesTheNewCity() {
        #expect(notice([sampleChange()]).headline(locale: enUS) == "Your time zone changed to Berlin.")
    }

    @Test func aLabeledAlarmIsNamedByItsTrimmedLabel() {
        let value = notice([sampleChange(label: "  Flight to Berlin ")])

        let lines = value.lines(locale: enUS).map(plain)

        #expect(lines == [
            "Flight to Berlin was set for Mon, Dec 21 at 9:10 AM. It now rings Tue, Dec 22 at 9:10 AM."
        ])
    }

    @Test func anUnlabeledAlarmIsNamedByItsNewTime() {
        let value = notice([sampleChange(label: "   ")])

        let lines = value.lines(locale: enUS).map(plain)

        #expect(lines == [
            "Your 9:10 AM alarm was set for Mon, Dec 21 at 9:10 AM. It now rings Tue, Dec 22 at 9:10 AM."
        ])
    }

    @Test func theNotificationHasOneFixedTitleAndABodyForOneOrSeveralChanges() {
        let one = notice([sampleChange(label: "Gym")])
        #expect(one.notificationTitle == "Time zone changed")
        #expect(
            plain(one.notificationBody(locale: enUS))
                == "Gym was set for Mon, Dec 21 at 9:10 AM. It now rings Tue, Dec 22 at 9:10 AM."
        )

        let several = notice([sampleChange(label: "Gym"), sampleChange(label: "Work"), sampleChange()])
        #expect(
            several.notificationBody(locale: enUS)
                == "Your time zone changed to Berlin. 3 alarms now ring on a different day. Open Birdi for details."
        )
    }

    @Test func theCityNameIsTheLastPathComponentWithSpaces() {
        #expect(TimeZoneChangeNotice.cityName("America/New_York") == "New York")
        #expect(TimeZoneChangeNotice.cityName("America/Argentina/Buenos_Aires") == "Buenos Aires")
        #expect(TimeZoneChangeNotice.cityName("UTC") == "UTC")
        #expect(TimeZoneChangeNotice.cityName("Asia/Kolkata") == "Kolkata")
    }

    @Test func anUnknownZoneIdentifierReadsAsGMTInsteadOfCrashing() {
        let value = TimeZoneChangeNotice(
            detectedAt: Date(timeIntervalSince1970: 1_800_000_000),
            oldZoneIdentifier: "Not/AZone",
            newZoneIdentifier: "Also/NotAZone",
            changes: [
                TimeZoneRingChange(
                    alarmID: UUID(), label: "Gym",
                    oldRing: Date(timeIntervalSince1970: 1_800_000_000),
                    newRing: Date(timeIntervalSince1970: 1_800_086_400)
                )
            ]
        )

        let line = plain(value.lines(locale: enUS).first ?? "")

        #expect(line == "Gym was set for Fri, Jan 15 at 8:00 AM. It now rings Sat, Jan 16 at 8:00 AM.")
        #expect(value.headline(locale: enUS) == "Your time zone changed to NotAZone.")
    }

    @Test func noTextHasAnEmDash() {
        let emDash = "\u{2014}"
        let value = notice([sampleChange(label: "Gym"), sampleChange()])
        var all = [value.headline(locale: enUS), value.notificationTitle, value.notificationBody(locale: enUS)]
        all += value.lines(locale: enUS)
        all.append(notice([sampleChange()]).notificationBody(locale: enUS))
        #expect(all.allSatisfy { !$0.contains(emDash) })
    }
}

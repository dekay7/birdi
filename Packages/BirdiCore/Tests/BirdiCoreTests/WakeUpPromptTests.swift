import Foundation
import Testing
@testable import BirdiCore

// Fixed zones and en_US throughout. Nothing here reads Date() or TimeZone.current.
//
// The check used in most tests: the alarm rings at 07:00, the delay is 5 minutes, so the "Are you up?"
// notification is due at 07:05:00 and the follow-up alarm rings at 07:06:00.

@Suite("Wake-Up Check prompt (CHK-02)")
struct WakeUpPromptTests {
    private let ny = makeCalendar("America/New_York")
    private let kolkata = makeCalendar("Asia/Kolkata")
    private let enUS = Locale(identifier: "en_US")

    private let idA = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
    private let idB = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

    /// Newer ICU data separates the time from AM or PM with a narrow no-break space. Fold every such
    /// space to a plain one so the same expectation holds on Linux and on Apple platforms.
    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    private func at(_ hour: Int, _ minute: Int, _ second: Int = 0, day: Int = 22) -> Date {
        makeDate(ny, 2026, 12, day, hour, minute, second)
    }

    private func spec(
        _ id: UUID,
        check: Bool = true,
        enabled: Bool = true,
        delay: Int = 5
    ) -> AlarmSpec {
        AlarmSpec(
            id: id,
            hour: 7,
            minute: 0,
            repeatDays: [],
            isEnabled: enabled,
            wakeUpCheckEnabled: check,
            wakeUpCheckDelayMinutes: delay
        )
    }

    /// The check entry the store holds for a ring at `ring`.
    private func checkEntry(_ id: UUID, ring: Date, delay: Int = 5, kind: OccurrenceKind = .wakeUpCheck) -> ScheduledOccurrence {
        let times = wakeUpCheckTimes(originalFire: ring, delayMinutes: delay)
        return ScheduledOccurrence(
            alarmKitID: UUID(),
            occurrence: Occurrence(
                alarmID: id,
                fireDate: kind == .wakeUpCheck ? times.alarmAt : ring,
                kind: kind,
                originalFireDate: ring
            )
        )
    }

    private func active(
        _ entries: [ScheduledOccurrence],
        specs: [AlarmSpec],
        handled: HandledOccurrences = .none,
        now: Date
    ) -> [ActiveWakeUpCheck] {
        activeWakeUpChecks(entries: entries, specs: specs, handled: handled, now: now)
    }

    // MARK: The window

    @Test func theWindowStartsWhenTheAlarmRingsAndThatMomentCounts() {
        let entries = [checkEntry(idA, ring: at(7, 0))]
        #expect(active(entries, specs: [spec(idA)], now: at(6, 59, 59)).isEmpty)
        #expect(active(entries, specs: [spec(idA)], now: at(7, 0, 0)).count == 1)
    }

    @Test func theCheckIsActiveBeforeItsNotificationIsDue() {
        // A person on Do Not Disturb may never see the notification, so the prompt must not wait for it.
        let entries = [checkEntry(idA, ring: at(7, 0))]
        #expect(active(entries, specs: [spec(idA)], now: at(7, 0, 30)).count == 1)
        #expect(active(entries, specs: [spec(idA)], now: at(7, 4, 59)).count == 1)
    }

    @Test func anActiveCheckCarriesItsRingNotificationAndFollowUpTimes() {
        let ring = at(7, 0)
        let result = active([checkEntry(idA, ring: ring)], specs: [spec(idA)], now: at(7, 5, 0))

        #expect(result.count == 1)
        #expect(result.first?.alarmID == idA)
        #expect(result.first?.originalFireDate == ring)
        #expect(result.first?.notifyAt == at(7, 5, 0))
        #expect(result.first?.followUpAt == at(7, 6, 0))
        #expect(result.first?.ref == OccurrenceRef(alarmID: idA, originalFireDate: ring))
    }

    @Test func theCheckIsStillActiveOneSecondBeforeTheFollowUpRings() {
        let result = active([checkEntry(idA, ring: at(7, 0))], specs: [spec(idA)], now: at(7, 5, 59))
        #expect(result.count == 1)
    }

    @Test func theWindowEndsWhenTheFollowUpRings() {
        let entries = [checkEntry(idA, ring: at(7, 0))]
        #expect(active(entries, specs: [spec(idA)], now: at(7, 6, 0)).isEmpty)
        #expect(active(entries, specs: [spec(idA)], now: at(7, 6, 1)).isEmpty)
        #expect(active(entries, specs: [spec(idA)], now: at(9, 0, 0)).isEmpty)
    }

    @Test func aRingTimeInTheFutureIsNeverActive() {
        let entries = [checkEntry(idA, ring: at(7, 0))]
        #expect(active(entries, specs: [spec(idA)], now: at(6, 0, 0)).isEmpty)
        #expect(active(entries, specs: [spec(idA)], now: makeDate(ny, 2026, 12, 21, 12)).isEmpty)
    }

    @Test func theNotificationTimeComesFromTheOffsetConstantNotAHardCodedSixty() {
        // The follow-up time minus the offset is the start, whatever the offset is.
        let ring = at(7, 0)
        let entry = checkEntry(idA, ring: ring)
        let result = active([entry], specs: [spec(idA)], now: at(7, 5, 30))

        #expect(result.first?.notifyAt == entry.occurrence.fireDate.addingTimeInterval(-WakeUpCheckTiming.alarmOffsetSeconds))
        #expect(result.first?.followUpAt == entry.occurrence.fireDate)
    }

    @Test(arguments: [3, 5, 10, 15])
    func theNotificationIsDueTheDelayAfterTheRing(delay: Int) {
        let ring = at(7, 0)
        let entries = [checkEntry(idA, ring: ring, delay: delay)]
        let specs = [spec(idA, delay: delay)]
        let due = ring.addingTimeInterval(Double(delay) * 60)

        #expect(active(entries, specs: specs, now: ring.addingTimeInterval(-1)).isEmpty)
        #expect(active(entries, specs: specs, now: due.addingTimeInterval(-1)).count == 1)
        #expect(active(entries, specs: specs, now: due).first?.notifyAt == due)
        #expect(active(entries, specs: specs, now: due.addingTimeInterval(59)).count == 1)
        #expect(active(entries, specs: specs, now: due.addingTimeInterval(60)).isEmpty)
    }

    // MARK: Answers and alarms

    @Test func anAnsweredOccurrenceIsNotActive() {
        let ring = at(7, 0)
        let handled = HandledOccurrences(resolvedWakeUpChecks: [OccurrenceRef(alarmID: idA, originalFireDate: ring)])
        let result = active([checkEntry(idA, ring: ring)], specs: [spec(idA)], handled: handled, now: at(7, 5, 30))
        #expect(result.isEmpty)
    }

    @Test func anAnswerForAnotherDaysOccurrenceOfTheSameAlarmDoesNotHideThisOne() {
        let yesterday = at(7, 0, day: 21)
        let handled = HandledOccurrences(
            resolvedWakeUpChecks: [OccurrenceRef(alarmID: idA, originalFireDate: yesterday)]
        )
        let result = active([checkEntry(idA, ring: at(7, 0))], specs: [spec(idA)], handled: handled, now: at(7, 5, 30))
        #expect(result.count == 1)
    }

    @Test func anAlarmMissingFromTheSpecsOrWithTheCheckOffIsNotActive() {
        let entries = [checkEntry(idA, ring: at(7, 0))]
        #expect(active(entries, specs: [], now: at(7, 5, 30)).isEmpty)
        #expect(active(entries, specs: [spec(idB)], now: at(7, 5, 30)).isEmpty)
        #expect(active(entries, specs: [spec(idA, check: false)], now: at(7, 5, 30)).isEmpty)
    }

    @Test func aOneTimeAlarmThatSwitchedItselfOffStillHasItsCheck() {
        let entries = [checkEntry(idA, ring: at(7, 0))]
        let result = active(entries, specs: [spec(idA, check: true, enabled: false)], now: at(7, 5, 30))
        #expect(result.count == 1)
    }

    @Test func aPrimaryEntryIsNeverListed() {
        let primary = checkEntry(idA, ring: at(7, 0), kind: .primary)
        #expect(active([primary], specs: [spec(idA)], now: at(7, 5, 30)).isEmpty)
        #expect(active([primary], specs: [spec(idA)], now: at(7, 0, 0)).isEmpty)
    }

    // MARK: Order and duplicates

    @Test func theSoonestFollowUpComesFirst() {
        // B rang at 07:00:00 (follow-up 07:06:00), A rang at 07:00:30 (follow-up 07:06:30). Both are active
        // at 07:05:45.
        let entries = [
            checkEntry(idA, ring: at(7, 0, 30)),
            checkEntry(idB, ring: at(7, 0)),
        ]
        let specs = [spec(idA), spec(idB)]

        let result = active(entries, specs: specs, now: at(7, 5, 45))

        #expect(result.map(\.alarmID) == [idB, idA])
    }

    @Test func equalFollowUpTimesAreOrderedByAlarmID() {
        let entries = [
            checkEntry(idB, ring: at(7, 0)),
            checkEntry(idA, ring: at(7, 0)),
        ]
        let specs = [spec(idA), spec(idB)]

        let result = active(entries, specs: specs, now: at(7, 5, 30))

        #expect(result.map(\.alarmID) == [idA, idB])
    }

    @Test func theSameOccurrenceListedTwiceGivesOneResult() {
        let ring = at(7, 0)
        let entries = [checkEntry(idA, ring: ring), checkEntry(idA, ring: ring)]

        let result = active(entries, specs: [spec(idA)], now: at(7, 5, 30))

        #expect(result.count == 1)
    }

    @Test func anEmptyStoreGivesAnEmptyList() {
        #expect(active([], specs: [spec(idA)], now: at(7, 5, 30)).isEmpty)
    }

    // MARK: The next start (for the in-app timer)

    @Test func theNextStartIsTheEarliestRingTimeStillAhead() {
        // A rings 07:00 and B rings 07:02. A window starts when its alarm rings.
        let entries = [checkEntry(idB, ring: at(7, 2)), checkEntry(idA, ring: at(7, 0))]
        let specs = [spec(idA), spec(idB)]

        #expect(nextWakeUpCheckStart(entries: entries, specs: specs, handled: .none, now: at(6, 59)) == at(7, 0))
        #expect(nextWakeUpCheckStart(entries: entries, specs: specs, handled: .none, now: at(7, 0, 1)) == at(7, 2))
    }

    @Test func aStartThatIsNowIsActiveAndNotAhead() {
        let entries = [checkEntry(idA, ring: at(7, 0))]

        #expect(nextWakeUpCheckStart(entries: entries, specs: [spec(idA)], handled: .none, now: at(7, 0)) == nil)
        #expect(active(entries, specs: [spec(idA)], now: at(7, 0)).count == 1)
    }

    @Test func thereIsNoNextStartOnceEveryWindowHasOpened() {
        let entries = [checkEntry(idA, ring: at(7, 0))]
        #expect(nextWakeUpCheckStart(entries: entries, specs: [spec(idA)], handled: .none, now: at(7, 5, 30)) == nil)
        #expect(nextWakeUpCheckStart(entries: entries, specs: [spec(idA)], handled: .none, now: at(8, 0)) == nil)
        #expect(nextWakeUpCheckStart(entries: [], specs: [spec(idA)], handled: .none, now: at(7, 0)) == nil)
    }

    @Test func theNextStartLeavesOutAnsweredChecksOffChecksUnknownAlarmsAndPrimaries() {
        let ring = at(7, 0)
        let answered = HandledOccurrences(resolvedWakeUpChecks: [OccurrenceRef(alarmID: idA, originalFireDate: ring)])
        let now = at(6, 0)

        #expect(nextWakeUpCheckStart(entries: [checkEntry(idA, ring: ring)], specs: [spec(idA)], handled: answered, now: now) == nil)
        #expect(nextWakeUpCheckStart(entries: [checkEntry(idA, ring: ring)], specs: [spec(idA, check: false)], handled: .none, now: now) == nil)
        #expect(nextWakeUpCheckStart(entries: [checkEntry(idA, ring: ring)], specs: [spec(idB)], handled: .none, now: now) == nil)
        #expect(nextWakeUpCheckStart(entries: [checkEntry(idA, ring: ring, kind: .primary)], specs: [spec(idA)], handled: .none, now: now) == nil)
    }

    // MARK: Prompt text

    @Test func theLabelIsUsedAndTrimmed() {
        let text = WakeUpPromptText.make(
            label: "  Gym  ",
            ring: at(7, 0),
            followUp: at(7, 6),
            calendar: ny,
            locale: enUS
        )

        #expect(plain(text.detail) == "Gym rang at 7:00 AM.")
    }

    @Test func aMissingOrBlankLabelReadsYourAlarm() {
        for label in ["", "   ", "\n"] {
            let text = WakeUpPromptText.make(
                label: label,
                ring: at(7, 0),
                followUp: at(7, 6),
                calendar: ny,
                locale: enUS
            )
            #expect(plain(text.detail) == "Your alarm rang at 7:00 AM.")
        }
    }

    @Test func theFollowUpLineNamesTheFollowUpTime() {
        let text = WakeUpPromptText.make(
            label: "Gym",
            ring: at(7, 0),
            followUp: at(7, 6),
            calendar: ny,
            locale: enUS
        )

        #expect(plain(text.followUpLine) == "A follow-up alarm rings at 7:06 AM unless you tell Birdi you are up.")
    }

    @Test func theTitleAndTheButtonTitlesAreFixed() {
        let text = WakeUpPromptText.make(
            label: "",
            ring: at(7, 0),
            followUp: at(7, 6),
            calendar: ny,
            locale: enUS
        )

        #expect(text.title == "Are you up?")
        #expect(WakeUpPromptText.confirmTitle == "I'm up")
        #expect(WakeUpPromptText.declineTitle == "Not yet")
    }

    @Test func timesUseTheCalendarsZone() {
        // One instant, two zones: 07:00 in New York is 17:30 in Kolkata.
        let ring = at(7, 0)
        let followUp = at(7, 6)

        let newYork = WakeUpPromptText.make(label: "", ring: ring, followUp: followUp, calendar: ny, locale: enUS)
        let india = WakeUpPromptText.make(label: "", ring: ring, followUp: followUp, calendar: kolkata, locale: enUS)

        #expect(plain(newYork.detail) == "Your alarm rang at 7:00 AM.")
        #expect(plain(india.detail) == "Your alarm rang at 5:30 PM.")
        #expect(plain(india.followUpLine).contains("5:36 PM"))
    }

    @Test func timesUseTheGivenLocale() {
        let german = Locale(identifier: "de_DE")
        let text = WakeUpPromptText.make(
            label: "",
            ring: at(7, 0),
            followUp: at(7, 6),
            calendar: ny,
            locale: german
        )

        #expect(plain(text.detail).contains("07:00"))
        #expect(!plain(text.detail).contains("AM"))
    }

    @Test func noStringHasAnEmDash() {
        let text = WakeUpPromptText.make(
            label: "Gym",
            ring: at(7, 0),
            followUp: at(7, 6),
            calendar: ny,
            locale: enUS
        )
        let all = [
            text.title, text.detail, text.followUpLine,
            WakeUpPromptText.confirmTitle, WakeUpPromptText.declineTitle,
        ]
        for string in all {
            #expect(!string.contains("\u{2014}"), "\(string)")
        }
    }
}

import BirdiCore
import BirdiShared
import SwiftData
import XCTest

@testable import Birdi

/// The Next Alarm card's state (HOME-02, D-01, D-03, D-04), first on plain specs and then through the real
/// library, scheduler and recorder on the fake engine.
///
/// The clock is Monday 2026-12-21 12:00 in New York in en_US. The alarm is 07:00 Monday to Friday, so the
/// next ring is Tuesday 2026-12-22 07:00.
@MainActor
final class NextAlarmCardModelTests: XCTestCase {
    private let calendar = SchedulerHarness.newCalendar()
    private let locale = Locale(identifier: "en_US")
    private let alarmID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!

    private func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    /// Newer ICU data separates the time from AM or PM with a narrow no-break space. Fold every such space
    /// so the expected strings can be written with an ordinary one.
    private func plain(_ text: String?) -> String? {
        text?.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    private func weekdaySpec(sunrise: Bool = true, skipped: Date? = nil, enabled: Bool = true) -> AlarmSpec {
        AlarmSpec(
            id: alarmID,
            hour: 7,
            minute: 0,
            repeatDays: [2, 3, 4, 5, 6],
            isEnabled: enabled,
            skippedOccurrence: skipped,
            sunriseEnabled: sunrise,
            sunriseDurationMinutes: 20
        )
    }

    private func make(
        _ specs: [AlarmSpec],
        now: Date,
        labels: [UUID: String]? = nil,
        handled: HandledOccurrences = .none
    ) -> NextAlarmCardModel? {
        NextAlarmCardModel.make(
            alarms: specs,
            labels: labels ?? [alarmID: "Work"],
            now: now,
            calendar: calendar,
            locale: locale,
            handled: handled
        )
    }

    // MARK: Tracer (HOME-02)

    func testTracerCardShowsTheNextRingTheLabelAndTheSunriseStart() throws {
        let model = try XCTUnwrap(make([weekdaySpec()], now: date(day: 21, hour: 12)))

        XCTAssertEqual(plain(model.timeText), "Tue 7:00 AM")
        XCTAssertEqual(model.label, "Work")
        XCTAssertEqual(plain(model.sunriseText), "Sunrise starts 6:40 AM")
        XCTAssertFalse(model.showsImUp)
        XCTAssertTrue(model.canSkip)
        XCTAssertNil(model.skipHint)
        XCTAssertNil(model.skippedText)
        XCTAssertEqual(model.upcomingAlarmID, alarmID)
        XCTAssertEqual(model.upcomingFireDate, date(day: 22, hour: 7))
    }

    // MARK: I'm Up window (D-03, ACT-02)

    func testImUpAppearsWhenTheSunriseWindowOpensAndNotBefore() throws {
        let spec = weekdaySpec()

        XCTAssertFalse(try XCTUnwrap(make([spec], now: date(day: 22, hour: 6, minute: 39))).showsImUp)
        XCTAssertTrue(try XCTUnwrap(make([spec], now: date(day: 22, hour: 6, minute: 40))).showsImUp)
        XCTAssertTrue(try XCTUnwrap(make([spec], now: date(day: 22, hour: 6, minute: 45))).showsImUp)
    }

    func testWithoutSunriseThereIsNoSunriseLineAndTheWindowIsThirtyMinutes() throws {
        let spec = weekdaySpec(sunrise: false)

        let early = try XCTUnwrap(make([spec], now: date(day: 22, hour: 6, minute: 29)))
        XCTAssertNil(early.sunriseText)
        XCTAssertFalse(early.showsImUp)
        XCTAssertTrue(try XCTUnwrap(make([spec], now: date(day: 22, hour: 6, minute: 30))).showsImUp)
    }

    func testImUpDisappearsOnceTheAlarmHasFiredAndTheCardMovesToTheNextRing() throws {
        let model = try XCTUnwrap(make([weekdaySpec()], now: date(day: 22, hour: 7, minute: 1)))

        XCTAssertFalse(model.showsImUp)
        XCTAssertEqual(plain(model.timeText), "Wed 7:00 AM")
    }

    // MARK: Skip Next and Undo (D-01, D-04)

    func testAfterSkipNextTheCardShowsTheSkipAndTheFollowingRingWithOneSkipAtATime() throws {
        let spec = weekdaySpec(skipped: date(day: 22, hour: 7))

        let model = try XCTUnwrap(make([spec], now: date(day: 21, hour: 12)))

        XCTAssertEqual(plain(model.skippedText), "Skipped Tue 7:00 AM")
        XCTAssertEqual(model.skippedAlarmID, alarmID)
        XCTAssertEqual(plain(model.timeText), "Wed 7:00 AM")
        XCTAssertFalse(model.canSkip)
        XCTAssertEqual(model.skipHint, "One skip at a time")
    }

    func testTheSkipLineGoesAwayOnceItsTimeHasPassed() throws {
        let spec = weekdaySpec(skipped: date(day: 22, hour: 7))

        let model = try XCTUnwrap(make([spec], now: date(day: 22, hour: 7, minute: 1)))

        XCTAssertNil(model.skippedText)
        XCTAssertEqual(plain(model.timeText), "Wed 7:00 AM")
        XCTAssertTrue(model.canSkip)
    }

    // MARK: Which alarm the card shows (D-04)

    func testNoEnabledAlarmsGivesNoCard() {
        XCTAssertNil(make([], now: date(day: 21, hour: 12)))
        XCTAssertNil(make([weekdaySpec(enabled: false)], now: date(day: 21, hour: 12)))
    }

    func testTheCardShowsTheSoonestRingAcrossAllAlarms() throws {
        let early = AlarmSpec(
            id: UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!,
            hour: 6,
            minute: 30,
            repeatDays: [2, 3, 4, 5, 6],
            sunriseEnabled: false
        )
        let model = try XCTUnwrap(
            make([weekdaySpec(), early], now: date(day: 21, hour: 12), labels: [early.id: "  ", alarmID: "Work"])
        )

        XCTAssertEqual(plain(model.timeText), "Tue 6:30 AM")
        XCTAssertEqual(model.upcomingAlarmID, early.id)
        XCTAssertEqual(model.label, "Alarm", "an empty label shows the default")
        XCTAssertNil(model.sunriseText)
    }

    func testAnOccurrenceDismissedEarlyIsLeftOutOfTheUpcomingRing() throws {
        let tuesday = date(day: 22, hour: 7)
        let handled = HandledOccurrences(
            dismissedEarly: [OccurrenceRef(alarmID: alarmID, originalFireDate: tuesday)]
        )

        let model = try XCTUnwrap(make([weekdaySpec()], now: date(day: 22, hour: 6, minute: 50), handled: handled))

        XCTAssertEqual(plain(model.timeText), "Wed 7:00 AM")
        XCTAssertFalse(model.showsImUp)
    }

    // MARK: Bedside Mode availability (BED-01)

    private func makeForBedside(ringsOnThisDevice: Bool, alarmsAuthorized: Bool) throws -> NextAlarmCardModel {
        try XCTUnwrap(
            NextAlarmCardModel.make(
                alarms: [weekdaySpec()],
                labels: [alarmID: "Work"],
                now: date(day: 21, hour: 12),
                calendar: calendar,
                locale: locale,
                handled: .none,
                ringsOnThisDevice: ringsOnThisDevice,
                alarmsAuthorized: alarmsAuthorized
            )
        )
    }

    func testBedsideIsOnWithTheStartHintByDefault() throws {
        let model = try XCTUnwrap(make([weekdaySpec()], now: date(day: 21, hour: 12)))

        XCTAssertTrue(model.canStartBedside)
        XCTAssertEqual(model.bedsideHint, "Dims the screen and keeps it on until your alarm.")
    }

    func testBedsideIsOffWithTheRingOffHintWhenThisDeviceDoesNotRingAlarms() throws {
        let model = try makeForBedside(ringsOnThisDevice: false, alarmsAuthorized: true)

        XCTAssertFalse(model.canStartBedside)
        XCTAssertEqual(model.bedsideHint, "Turn on Ring Alarms on This Device to use Bedside Mode.")
    }

    func testBedsideIsOffWhenAlarmPermissionIsNotGranted() throws {
        let model = try makeForBedside(ringsOnThisDevice: true, alarmsAuthorized: false)

        XCTAssertFalse(model.canStartBedside)
    }

    // MARK: Through the library (HOME-02, ACT-01, ACT-02)

    private func cardModel(_ r: RecorderHarness, alarm: WakeAlarm) -> NextAlarmCardModel? {
        NextAlarmCardModel.make(
            alarms: [alarm.spec],
            labels: [alarm.id: alarm.label],
            now: r.h.clock.now,
            calendar: r.h.calendar,
            locale: locale,
            handled: r.recorder.handledOccurrences()
        )
    }

    func testFlowSkipNextThenUndoRestoresTheOccurrenceOnTheCard() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        let before = try XCTUnwrap(cardModel(r, alarm: alarm))
        XCTAssertEqual(plain(before.timeText), "Tue 7:00 AM")
        XCTAssertNil(before.skippedText)

        await r.library.skipNext(alarm)

        let skipped = try XCTUnwrap(cardModel(r, alarm: alarm))
        XCTAssertEqual(plain(skipped.skippedText), "Skipped Tue 7:00 AM")
        XCTAssertEqual(plain(skipped.timeText), "Wed 7:00 AM")
        XCTAssertFalse(skipped.canSkip)
        XCTAssertEqual(skipped.skipHint, "One skip at a time")

        await r.library.undoSkip(alarm)

        let restored = try XCTUnwrap(cardModel(r, alarm: alarm))
        XCTAssertNil(restored.skippedText)
        XCTAssertEqual(plain(restored.timeText), "Tue 7:00 AM")
        XCTAssertTrue(restored.canSkip)
        XCTAssertNil(restored.skipHint)
    }

    func testFlowImUpInsideTheWindowMovesTheCardToTheNextRing() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        r.h.clock.now = r.date(day: 22, hour: 6, minute: 45)

        let open = try XCTUnwrap(cardModel(r, alarm: alarm))
        XCTAssertTrue(open.showsImUp)
        let fireDate = try XCTUnwrap(open.upcomingFireDate)

        let worked = await r.library.imUp(alarm, occurrence: fireDate)

        XCTAssertTrue(worked)
        let after = try XCTUnwrap(cardModel(r, alarm: alarm))
        XCTAssertEqual(plain(after.timeText), "Wed 7:00 AM")
        XCTAssertFalse(after.showsImUp)
    }

    func testFlowACardTapOutsideTheWindowIsRefusedByTheLibrary() async throws {
        let r = try RecorderHarness()
        let alarm = await r.library.create(AlarmDraft.newAlarm())
        r.h.clock.now = r.date(day: 22, hour: 6, minute: 39)
        let model = try XCTUnwrap(cardModel(r, alarm: alarm))
        XCTAssertFalse(model.showsImUp)

        // The button is hidden here, but a stale tap must still change nothing (T-01-25).
        let fireDate = try XCTUnwrap(model.upcomingFireDate)
        let worked = await r.library.imUp(alarm, occurrence: fireDate)

        XCTAssertFalse(worked)
        XCTAssertTrue(try r.records().isEmpty)
    }
}

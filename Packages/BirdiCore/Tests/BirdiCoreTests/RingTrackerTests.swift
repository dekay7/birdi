import Foundation
import Testing
@testable import BirdiCore

// Birdi learns that its own alarm started and stopped ringing from the live alarm updates AlarmKit already
// pushes (D-12). The tracker is pure: the caller passes the live set, the alarms it cares about and the moment.

@Suite("Ring tracker (ACT-04)")
struct RingTrackerTests {
    private let fire = Date(timeIntervalSince1970: 1_800_000_000)
    private let a = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
    private let b = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!
    private let stranger = UUID(uuidString: "00000000-0000-0000-0000-0000000000FF")!

    private func live(_ id: UUID, _ state: LiveAlarmState) -> LiveAlarm {
        LiveAlarm(id: id, state: state)
    }

    @Test("a target going scheduled then alerting begins once, however often it is repeated")
    func beginsOnce() {
        var tracker = RingTracker()
        let targets = [a: fire]

        #expect(tracker.ingest([live(a, .scheduled)], targets: targets, now: fire.addingTimeInterval(-60)).isEmpty)
        #expect(tracker.ingest([live(a, .alerting)], targets: targets, now: fire) == [.began(a)])
        #expect(tracker.ingest([live(a, .alerting)], targets: targets, now: fire.addingTimeInterval(1)).isEmpty)
    }

    @Test("alerting then gone ends once, even when the entry is no longer a target")
    func endsWhenItDisappears() {
        var tracker = RingTracker()
        let targets = [a: fire]
        _ = tracker.ingest([live(a, .alerting)], targets: targets, now: fire)

        #expect(tracker.ingest([], targets: targets, now: fire.addingTimeInterval(30)) == [.ended(a)])
        #expect(tracker.ingest([], targets: targets, now: fire.addingTimeInterval(31)).isEmpty)
        #expect(tracker.ingest([], targets: [:], now: fire.addingTimeInterval(32)).isEmpty)
    }

    @Test("alerting then scheduled again (a snooze-like state) also ends")
    func endsWhenItGoesBackToScheduled() {
        var tracker = RingTracker()
        let targets = [a: fire]
        _ = tracker.ingest([live(a, .alerting)], targets: targets, now: fire)

        #expect(tracker.ingest([live(a, .scheduled)], targets: targets, now: fire.addingTimeInterval(5)) == [.ended(a)])
        #expect(tracker.ingest([live(a, .scheduled)], targets: targets, now: fire.addingTimeInterval(6)).isEmpty)
    }

    @Test("a target that is gone before its fire date gives nothing")
    func goneBeforeTheFireDateIsNotARing() {
        var tracker = RingTracker()
        let targets = [a: fire]
        _ = tracker.ingest([live(a, .scheduled)], targets: targets, now: fire.addingTimeInterval(-600))

        #expect(tracker.ingest([], targets: targets, now: fire.addingTimeInterval(-300)).isEmpty)
        #expect(tracker.ingest([], targets: targets, now: fire.addingTimeInterval(-1)).isEmpty)
    }

    @Test("a target gone at or after its fire date without ever alerting ends exactly once")
    func missedAlertingStillEnds() {
        var tracker = RingTracker()
        let targets = [a: fire]
        _ = tracker.ingest([live(a, .scheduled)], targets: targets, now: fire.addingTimeInterval(-600))

        #expect(tracker.ingest([], targets: targets, now: fire) == [.ended(a)])
        #expect(tracker.ingest([], targets: targets, now: fire.addingTimeInterval(1)).isEmpty)
        #expect(tracker.ingest([], targets: targets, now: fire.addingTimeInterval(60)).isEmpty)
    }

    @Test("an alerting id that is not a target gives nothing, now or when it stops")
    func strangersAreIgnored() {
        var tracker = RingTracker()
        let targets = [a: fire.addingTimeInterval(3600)]

        #expect(tracker.ingest([live(a, .scheduled), live(stranger, .alerting)], targets: targets, now: fire).isEmpty)
        #expect(tracker.ingest([live(a, .scheduled)], targets: targets, now: fire.addingTimeInterval(10)).isEmpty)
        #expect(tracker.ingest([live(a, .scheduled)], targets: [:], now: fire.addingTimeInterval(20)).isEmpty)
    }

    @Test("several events in one ingest come out sorted by uuid string")
    func eventsAreSorted() {
        var tracker = RingTracker()
        let targets = [a: fire, b: fire]

        #expect(
            tracker.ingest([live(b, .alerting), live(a, .alerting)], targets: targets, now: fire)
                == [.began(a), .began(b)]
        )
        #expect(tracker.ingest([], targets: targets, now: fire.addingTimeInterval(9)) == [.ended(a), .ended(b)])
    }

    @Test("an alarm that rings again after it ended begins again")
    func ringingAgainBeginsAgain() {
        var tracker = RingTracker()
        let targets = [a: fire]
        _ = tracker.ingest([live(a, .alerting)], targets: targets, now: fire)
        _ = tracker.ingest([live(a, .scheduled)], targets: targets, now: fire.addingTimeInterval(5))

        #expect(tracker.ingest([live(a, .alerting)], targets: targets, now: fire.addingTimeInterval(540)) == [.began(a)])
    }
}

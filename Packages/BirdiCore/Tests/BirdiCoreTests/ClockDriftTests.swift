import Foundation
import Testing
@testable import BirdiCore

// The Bedside clock moves a few points each minute so a night of the same digits does not burn into an OLED
// panel (BED-04, D-05). Nothing here reads Date() or TimeZone.current.

@Suite("Bedside clock drift (BED-04)")
struct ClockDriftTests {
    private let ny = makeCalendar("America/New_York")

    @Test("the same minute always gives the same offset")
    func sameMinuteSameOffset() {
        for index in [0, 1, 7, 29_000_000, 29_704_321, -5] {
            #expect(ClockDrift.offset(forMinute: index) == ClockDrift.offset(forMinute: index))
        }
    }

    @Test("every offset stays within the 8 point radius and never repeats the minute before")
    func boundedAndNeverTheSameTwiceInARow() {
        #expect(ClockDrift.radius == 8)
        for index in 0..<1000 {
            let offset = ClockDrift.offset(forMinute: index)
            #expect(offset.x * offset.x + offset.y * offset.y <= 64, "minute \(index) is outside the radius")
            #expect(offset != ClockDrift.offset(forMinute: index - 1), "minute \(index) repeats the one before")
        }
    }

    @Test("a run of real present-day minute indexes also never repeats")
    func neverTheSameAroundRealIndexes() {
        let start = ClockDrift.minuteIndex(for: makeDate(ny, 2026, 12, 22, 0, 0))
        for index in start..<(start + 5000) {
            #expect(ClockDrift.offset(forMinute: index) != ClockDrift.offset(forMinute: index - 1))
        }
    }

    @Test("all four quadrants are visited over a thousand minutes")
    func everyQuadrantAppears() {
        var seen = Set<String>()
        for index in 0..<1000 {
            let offset = ClockDrift.offset(forMinute: index)
            seen.insert("\(offset.x >= 0 ? "right" : "left")-\(offset.y >= 0 ? "down" : "up")")
        }
        #expect(seen.count == 4)
    }

    @Test("the minute index is the same for the whole minute and one higher at the next")
    func minuteIndexChangesOnTheMinute() {
        let start = ClockDrift.minuteIndex(for: makeDate(ny, 2026, 12, 22, 6, 0, 0))
        #expect(ClockDrift.minuteIndex(for: makeDate(ny, 2026, 12, 22, 6, 0, 59)) == start)
        #expect(ClockDrift.minuteIndex(for: makeDate(ny, 2026, 12, 22, 6, 1, 0)) == start + 1)
    }
}

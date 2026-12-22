import Foundation
import Testing
@testable import BirdiCore

// The wake window is a function of the clock you hand it (SUN-01, D-04). Nothing here reads Date().

@Suite("Wake window (SUN-01)")
struct WakeWindowTests {
    private let ny = makeCalendar("America/New_York")

    private func at(_ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        makeDate(ny, 2026, 12, 22, hour, minute, second)
    }

    private func window(sunriseEnabled: Bool = true, minutes: Int = 20) -> WakeWindow {
        let spec = AlarmSpec(hour: 7, minute: 0, sunriseEnabled: sunriseEnabled, sunriseDurationMinutes: minutes)
        return WakeWindow(fireDate: at(7, 0), spec: spec)
    }

    @Test("a 20 minute sunrise at 07:00 starts at 06:40")
    func startIsTheSunriseDurationBeforeTheAlarm() {
        let w = window()
        #expect(w.start == at(6, 40))
        #expect(w.fireDate == at(7, 0))
        for minutes in SunriseConfig.durationOptions {
            #expect(window(minutes: minutes).start == at(7, 0).addingTimeInterval(-Double(minutes) * 60))
        }
    }

    @Test("with sunrise off the window is the 30 minute I'm Up window")
    func sunriseOffUsesThirtyMinutes() {
        let w = window(sunriseEnabled: false, minutes: 10)
        #expect(w.start == at(6, 30))
        #expect(w.start == imUpWindowStart(fireDate: at(7, 0), spec: AlarmSpec(sunriseEnabled: false)))
    }

    @Test("progress is 0 at the start, 0.5 halfway, 1 at the alarm and after, clamped before")
    func progressAcrossTheWindow() {
        let w = window()
        #expect(w.progress(at: at(6, 40)) == 0)
        #expect(w.progress(at: at(6, 50)) == 0.5)
        #expect(w.progress(at: at(7, 0)) == 1)
        #expect(w.progress(at: at(7, 5)) == 1)
        #expect(w.progress(at: at(5, 0)) == 0)
        #expect(abs(w.progress(at: at(6, 45)) - 0.25) < 1e-12)
    }

    @Test("the phase is waiting before the window, ramping inside it, finished from the alarm on")
    func phases() {
        let w = window()
        #expect(w.phase(at: at(6, 39, 59)) == .waiting)
        #expect(w.phase(at: at(6, 40)) == .ramping)
        #expect(w.phase(at: at(6, 59, 59)) == .ramping)
        #expect(w.phase(at: at(7, 0)) == .finished)
        #expect(w.phase(at: at(9, 0)) == .finished)
        #expect(w.phase(at: at(0, 5)) == .waiting)
    }

    @Test("a window across a DST change is still exactly its length in elapsed time")
    func dstSafe() {
        // 2026-03-08 02:00 New York springs forward. A 30 minute window before 03:10 is 30 real minutes.
        let fire = makeDate(ny, 2026, 3, 8, 3, 10)
        let w = WakeWindow(fireDate: fire, spec: AlarmSpec(sunriseEnabled: true, sunriseDurationMinutes: 30))
        #expect(fire.timeIntervalSince(w.start) == 1800)
        #expect(w.progress(at: w.start.addingTimeInterval(900)) == 0.5)
    }

    @Test("an empty window does not divide by zero")
    func emptyWindow() {
        let w = WakeWindow(start: at(7, 0), fireDate: at(7, 0))
        #expect(w.progress(at: at(6, 59)) == 0)
        #expect(w.progress(at: at(7, 0)) == 1)
    }

    // MARK: The clock fades out as the ramp begins (D-04)

    @Test("the clock is fully visible before the window")
    func clockVisibleBeforeTheWindow() {
        let w = window()
        #expect(WakeWindow.clockFadeSeconds == 30)
        #expect(w.clockOpacity(at: at(3, 0)) == 1)
        #expect(w.clockOpacity(at: at(6, 39, 59)) == 1)
        #expect(w.clockOpacity(at: at(6, 40)) == 1)
    }

    @Test("the clock fades out linearly over the first 30 seconds: 0.5 at 15 seconds, 0 from 30 on")
    func clockFadesOverThirtySeconds() {
        let w = window()
        #expect(w.clockOpacity(at: at(6, 40, 15)) == 0.5)
        #expect(abs(w.clockOpacity(at: at(6, 40, 6)) - 0.8) < 1e-12)
        #expect(w.clockOpacity(at: at(6, 40, 30)) == 0)
        #expect(w.clockOpacity(at: at(6, 41)) == 0)
        #expect(w.clockOpacity(at: at(6, 55)) == 0)
    }

    @Test("the clock stays gone once the alarm time has passed")
    func clockStaysGoneWhenFinished() {
        let w = window()
        #expect(w.clockOpacity(at: at(7, 0)) == 0)
        #expect(w.clockOpacity(at: at(8, 0)) == 0)
    }

    @Test("the fade is measured from the window start, so a short or long sunrise fades the same")
    func clockFadeIsIndependentOfTheLength() {
        for minutes in SunriseConfig.durationOptions {
            let w = window(minutes: minutes)
            #expect(w.clockOpacity(at: w.start.addingTimeInterval(15)) == 0.5)
        }
    }

    // MARK: Light throttle (SUN-03, D-09)

    @Test("the first ramping tick sends, then one every 12 seconds and no sooner")
    func throttleSendsEveryTwelveSeconds() {
        let throttle = ThrottleProbe()
        let t0 = at(6, 50)

        #expect(LightThrottle.interval == 12)
        #expect(throttle.send(t0))
        #expect(!throttle.send(t0.addingTimeInterval(5), .ramping))
        #expect(!throttle.send(t0.addingTimeInterval(11), .ramping))
        #expect(throttle.send(t0.addingTimeInterval(12), .ramping))
        // The next one is counted from the last send, not from the start.
        #expect(!throttle.send(t0.addingTimeInterval(23), .ramping))
        #expect(throttle.send(t0.addingTimeInterval(24), .ramping))
    }

    @Test("ticking once a second through two minutes sends 10 or 11 times")
    func throttleOverTwoMinutes() {
        let throttle = ThrottleProbe()
        let t0 = at(6, 50)
        var sends = 0
        for second in 0..<120 where throttle.send(t0.addingTimeInterval(Double(second)), .ramping) {
            sends += 1
        }
        #expect(sends == 10)
    }

    @Test("waiting ticks never send, and the first ramping tick after them does")
    func throttleStaysQuietWhileWaiting() {
        let throttle = ThrottleProbe()
        let t0 = at(6, 30)

        for second in 0..<60 {
            #expect(!throttle.send(t0.addingTimeInterval(Double(second)), .waiting))
        }
        #expect(throttle.send(at(6, 40), .ramping))
    }

    @Test("the first finished tick sends once, even right after a ramping send, and later ones do not")
    func throttleSendsOneFinalUpdate() {
        let throttle = ThrottleProbe()
        let end = at(7, 0)

        #expect(throttle.send(end.addingTimeInterval(-1), .ramping))
        #expect(throttle.send(end, .finished))
        #expect(!throttle.send(end.addingTimeInterval(1), .finished))
        #expect(!throttle.send(end.addingTimeInterval(30), .finished))
        #expect(!throttle.send(end.addingTimeInterval(3600), .finished))
    }

    @Test("entering after the alarm time still sends the one final update")
    func throttleLateEntryFinished() {
        let throttle = ThrottleProbe()

        #expect(throttle.send(at(7, 5), .finished))
        #expect(!throttle.send(at(7, 5, 1), .finished))
    }
}

/// Calls a mutating throttle from inside `#expect`, which cannot take a mutating member itself.
private final class ThrottleProbe {
    private var throttle = LightThrottle()

    func send(_ time: Date, _ phase: WakePhase = .ramping) -> Bool {
        throttle.shouldSend(at: time, phase: phase)
    }
}

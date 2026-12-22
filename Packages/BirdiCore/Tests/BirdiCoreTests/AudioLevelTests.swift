import Foundation
import Testing
@testable import BirdiCore

/// A 20 minute window ending at an arbitrary "07:00", with the default maximum of 0.4.
private let alarmTime = Date(timeIntervalSince1970: 1_800_000_000)
private let window = WakeWindow(start: alarmTime.addingTimeInterval(-1200), fireDate: alarmTime)

/// `seconds` from the alarm time: negative is before it.
private func at(_ seconds: Double) -> Date {
    alarmTime.addingTimeInterval(seconds)
}

private func volume(at seconds: Double, started: Double? = -1200, maxVolume: Float = 0.4) -> Float {
    AudioLevel.volume(at: at(seconds), window: window, maxVolume: maxVolume, playbackStartedAt: started.map(at))
}

private func isClose(_ value: Float, _ expected: Double) -> Bool {
    abs(Double(value) - expected) < 1e-6
}

@Suite("Pre-alarm audio level (AUD-01, D-13, D-14)")
struct AudioLevelTests {
    @Test func silentBeforeTheWindow() {
        #expect(volume(at: -1201) == 0)
        #expect(volume(at: -3600) == 0)
    }

    @Test func followsTheSunrisesEasedCurveUpFromSilence() {
        #expect(volume(at: -1200) == 0)
        #expect(isClose(volume(at: -600), 0.4 * SunriseCurve.eased(0.5)))
        #expect(isClose(volume(at: -300), 0.4 * SunriseCurve.eased(0.75)))
    }

    @Test func reachesTheMaximumExactlyAtTheAlarmTime() {
        #expect(isClose(volume(at: 0), 0.4))
    }

    @Test func fadesOutOverOneSecondAndStaysSilent() {
        #expect(isClose(volume(at: 0.5), 0.2))
        #expect(volume(at: 1) == 0)
        #expect(volume(at: 60) == 0)
    }

    @Test func aLateStartRisesToTheCurveOverThreeSeconds() {
        #expect(volume(at: -300, started: -300) == 0)
        #expect(isClose(volume(at: -299, started: -300), 0.4 * SunriseCurve.eased(901.0 / 1200) / 3))
        #expect(isClose(volume(at: -297, started: -300), 0.4 * SunriseCurve.eased(903.0 / 1200)))
    }

    /// A start one second before the alarm has only reached a third of the level, and the fade starts there.
    @Test func theFadeStartsFromTheLevelReachedAtTheAlarmTime() {
        #expect(isClose(volume(at: 0, started: -1), 0.4 / 3))
        #expect(isClose(volume(at: 0.5, started: -1), 0.4 / 3 / 2))
    }

    @Test func aMaximumOutsideZeroToOneIsClamped() {
        #expect(volume(at: 0, maxVolume: 1.5) == 1)
        #expect(volume(at: 0, maxVolume: -1) == 0)
        #expect(volume(at: 0, maxVolume: .nan) == 0)
    }
}

@Suite("Pre-alarm audio route and resume rules (AUD-02, AUD-03)")
struct AudioPolicyTests {
    @Test(arguments: [
        [AudioPortKind.bluetooth], [.builtInReceiver], [.builtInSpeaker], [.airPlay], [.carAudio], [.other], [],
    ])
    func everythingButWiredHeadphonesGoesToTheSpeaker(outputs: [AudioPortKind]) {
        #expect(AudioRoutePolicy.shouldOverrideToSpeaker(outputs: outputs))
    }

    @Test(arguments: [[AudioPortKind.wiredHeadphones], [.bluetooth, .wiredHeadphones]])
    func wiredHeadphonesKeepTheSound(outputs: [AudioPortKind]) {
        #expect(!AudioRoutePolicy.shouldOverrideToSpeaker(outputs: outputs))
    }

    @Test func playbackResumesOnlyBeforeTheAlarmTime() {
        #expect(AudioResumePolicy.shouldResume(now: at(-1), fireDate: alarmTime))
        #expect(!AudioResumePolicy.shouldResume(now: at(0), fireDate: alarmTime))
        #expect(!AudioResumePolicy.shouldResume(now: at(60), fireDate: alarmTime))
    }
}

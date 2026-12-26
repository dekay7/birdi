import Foundation
import Testing
@testable import BirdiCore

@Suite("Heavy Sleeper copy (03-UI-SPEC)")
struct ChallengeTextTests {
    private let enUS = Locale(identifier: "en_US")

    /// Newer ICU data separates the time from AM or PM with a narrow no-break space.
    private func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    @Test func theRequiredTextsAreExact() {
        #expect(ChallengeText.escapeHatchTitle == "Can't complete challenge?")
        #expect(ChallengeText.openChallengeTitle == "Open challenge")
        #expect(
            ChallengeText.endMessage(hasOtherAlarm: true)
                == "Birdi stopped ringing after 30 minutes. Your next alarm is still set.")
        #expect(ChallengeText.endMessage(hasOtherAlarm: false) == "Birdi stopped ringing after 30 minutes.")
        #expect(
            ChallengeText.message(for: .camera, target: 50)
                == "Camera access is off. Birdi switched your alarm challenge to Tap.")
        #expect(
            ChallengeText.message(for: .microphone, target: 50)
                == "Microphone access is off. Birdi switched your alarm challenge to Tap.")
    }

    @Test func theOtherSwitchMessages() {
        #expect(ChallengeText.message(for: .escapeHatch, target: 100) == "Birdi switched to Tap. Tap the button 100 times.")
        #expect(ChallengeText.buttonStaysStillMessage == "The button stays in one place now.")
        #expect(
            ChallengeText.message(for: .speechModel, target: 50)
                == "Speech is not ready on this device. Birdi switched your alarm challenge to Tap.")
        #expect(
            ChallengeText.message(for: .speechUnsupported, target: 50)
                == "This device cannot check your phrase. Birdi switched your alarm challenge to Tap.")
        #expect(
            ChallengeText.message(for: .noAccelerometer, target: 50)
                == "This device cannot count shakes. Birdi switched your alarm challenge to Tap.")
    }

    @Test func theRingingLineOfEachType() {
        #expect(ChallengeText.ringingLine(type: .shake, count: 50, object: nil) == "Shake your phone 50 times")
        #expect(ChallengeText.ringingLine(type: .tap, count: 50, object: nil) == "Tap the button 50 times")
        #expect(ChallengeText.ringingLine(type: .mantra, count: 50, object: nil) == "Say your phrase 3 times")
        let mug = PhotoObjectCatalog.object(id: "mug")
        #expect(ChallengeText.ringingLine(type: .photoHunt, count: 50, object: mug) == "Find a mug or cup")
        #expect(
            ChallengeText.notRecognizedMessage(mug!)
                == "That does not look like a mug or cup. Move closer, add light and try again.")
    }

    @Test func theAlarmLineNamesTheLabelAndTheTime() {
        let ny = makeCalendar("America/New_York")
        let ring = makeDate(ny, 2026, 12, 22, 6, 30)
        #expect(plain(ChallengeText.alarmLine(label: "Work", time: ring, calendar: ny, locale: enUS)) == "Work, 6:30 AM")
        #expect(plain(ChallengeText.alarmLine(label: "  ", time: ring, calendar: ny, locale: enUS)) == "Alarm, 6:30 AM")
        #expect(
            plain(ChallengeText.earlyCompletionBody(time: ring, calendar: ny, locale: enUS))
                == "Your 6:30 AM alarm is off.")
    }

    @Test func countersAndCounts() {
        #expect(ChallengeText.accessibilityCounter(12, of: 50, type: .shake) == "12 of 50 shakes")
        #expect(ChallengeText.accessibilityCounter(12, of: 50, type: .tap) == "12 of 50 taps")
        #expect(ChallengeText.accessibilityCounter(1, of: 3, type: .mantra) == "1 of 3 repeats")
        #expect(ChallengeText.accessibilityCounter(0, of: 1, type: .photoHunt) == "0 of 1 found")
        #expect(ChallengeText.chosenCount(1) == "1 chosen")
        #expect(ChallengeText.chosenCount(5) == "5 chosen")
        #expect(ChallengeText.holdingLine(secondsLeft: 4) == "Keep holding: 4")
        #expect(ChallengeText.speechProgress(0.4) == "Getting speech ready: 40%")
        #expect(ChallengeText.speechProgress(nil) == "Getting speech ready")
    }

    @Test func noTextHasAnEmDashOrAnExclamationMark() {
        #expect(ChallengeText.all.count > 80)
        for text in ChallengeText.all {
            #expect(!text.contains("\u{2014}"), "\(text)")
            #expect(!text.contains("!"), "\(text)")
            #expect(!text.isEmpty)
        }
    }
}

import BirdiCore
import XCTest

@testable import Birdi

/// The words Birdi hears behind their seam (HS-05). Nothing here needs a microphone.
@MainActor
final class MantraListenerTests: XCTestCase {
    private let phrase = HeavySleeperConfig.defaultPhrase
    private var counter = MantraCounter(phrase: HeavySleeperConfig.defaultPhrase)
    private var events: [MantraEvent] = []

    private func listen(to listener: any MantraListening) {
        listener.onEvent = { [self] event in
            events.append(event)
            if case .final(let text) = event {
                _ = counter.addFinal(text)
            }
        }
    }

    func testThreeFinalSayingsCountThreeAndHeardNeverCounts() async {
        let listener = FakeMantraListener()
        listen(to: listener)
        await listener.start(phrase: phrase)
        for _ in 0..<3 {
            listener.emit(.heard(phrase))
        }
        XCTAssertEqual(counter.count, 0)
        for _ in 0..<3 {
            listener.emit(.final(phrase))
        }
        XCTAssertEqual(counter.count, 3)
        XCTAssertEqual(events.count, 6)
    }

    func testAnInterruptionOrFailureEndsListeningAndStartWorksAgain() async {
        for end in [MantraEvent.interrupted, .failed] {
            let listener = FakeMantraListener()
            listen(to: listener)
            await listener.start(phrase: phrase)
            XCTAssertTrue(listener.isListening)
            listener.emit(end)
            XCTAssertFalse(listener.isListening)
            await listener.start(phrase: phrase)
            XCTAssertTrue(listener.isListening)
        }
    }

    func testStopBeforeStartDoesNothing() {
        for listener in [FakeMantraListener(), SpeechMantraListener()] as [any MantraListening] {
            listen(to: listener)
            listener.stop()
            XCTAssertFalse(listener.isListening)
        }
        XCTAssertTrue(events.isEmpty)
    }

    func testTheDefaultPhraseIsHeardAsEnglishAndAnyOtherInTheDeviceLanguage() {
        let german = Locale(identifier: "de_DE")
        XCTAssertEqual(SpeechModel.locale(for: phrase, current: german).identifier, "en_US")
        XCTAssertEqual(SpeechModel.locale(for: "Ich bin jetzt wach", current: german), german)
    }

    /// The test host was never given the microphone, so the real listener must give up without asking.
    func testTheRealListenerWithoutAccessReportsFailed() async {
        let listener = SpeechMantraListener()
        listen(to: listener)
        await listener.start(phrase: phrase)
        XCTAssertEqual(events, [.failed])
        XCTAssertFalse(listener.isListening)
        await listener.start(phrase: phrase)
        XCTAssertEqual(events, [.failed, .failed])
    }
}

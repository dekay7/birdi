import BirdiCore
import Speech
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

/// Holds async work back until a test lets it go.
@MainActor
private final class Gate {
    private(set) var waiting = 0
    private var isOpen = false
    private var held: [CheckedContinuation<Void, Never>] = []

    func pass() async {
        guard !isOpen else { return }
        waiting += 1
        await withCheckedContinuation { held.append($0) }
    }

    func open() {
        isOpen = true
        held.forEach { $0.resume() }
        held = []
    }
}

/// What the Speech framework would answer, set by hand.
@MainActor
private final class Phone {
    var isAvailable = true
    var locale: Locale? = Locale(identifier: "en_US")
    var status = AssetInventory.Status.supported
    var downloadFails = false
    var statusGate: Gate?
    var downloadGate: Gate?
    private(set) var statusChecks = 0
    private(set) var downloads = 0

    var system: SpeechSystem {
        SpeechSystem(
            isAvailable: { self.isAvailable },
            supportedLocale: { _ in self.locale },
            status: { _ in
                self.statusChecks += 1
                await self.statusGate?.pass()
                return self.status
            },
            download: { _, report in
                self.downloads += 1
                report(0.4)
                await self.downloadGate?.pass()
                if self.downloadFails { throw CancellationError() }
                self.status = .installed
            })
    }
}

/// Is Mantra ready on this phone (HS-05)? Only `install` ever downloads.
@MainActor
final class SpeechModelTests: XCTestCase {
    private let phrase = "I am awake and ready for the day"
    private let english = Locale(identifier: "en_US")

    private func until(_ condition: () -> Bool) async {
        for _ in 0..<1000 where !condition() {
            await Task.yield()
        }
    }

    func testTheStateMapping() {
        func state(_ available: Bool, _ locale: Locale?, _ status: AssetInventory.Status) -> SpeechModelState {
            SpeechModel.state(isAvailable: available, supportedLocale: locale, status: status)
        }
        XCTAssertEqual(state(false, nil, .installed), .unsupportedDevice)
        XCTAssertEqual(state(true, nil, .installed), .unsupportedLanguage)
        XCTAssertEqual(state(true, english, .installed), .ready)
        XCTAssertEqual(state(true, english, .downloading), .downloading(nil))
        XCTAssertEqual(state(true, english, .supported), .notInstalled)
        XCTAssertEqual(state(true, english, .unsupported), .notInstalled)
    }

    func testANewModelIsUnknownAndNeverAfterARefresh() async {
        let statuses: [AssetInventory.Status] = [.unsupported, .supported, .downloading, .installed]
        for available in [true, false] {
            for locale in [english, nil] {
                for status in statuses {
                    let phone = Phone()
                    phone.isAvailable = available
                    phone.locale = locale
                    phone.status = status
                    let model = SpeechModel(system: phone.system)
                    XCTAssertEqual(model.state, .unknown)
                    await model.refresh(phrase: phrase)
                    XCTAssertNotEqual(model.state, .unknown)
                }
            }
        }
    }

    func testTwoRefreshesAtOnceShareOneCheck() async {
        let phone = Phone()
        let gate = Gate()
        phone.statusGate = gate
        let model = SpeechModel(system: phone.system)
        let first = Task { await model.refresh(phrase: phrase) }
        let second = Task { await model.refresh(phrase: phrase) }
        await until { gate.waiting > 0 }
        for _ in 0..<50 { await Task.yield() }
        gate.open()
        await first.value
        await second.value
        XCTAssertEqual(phone.statusChecks, 1)
        XCTAssertEqual(model.state, .notInstalled)
    }

    func testRefreshNeverStartsADownload() async {
        let phone = Phone()
        let model = SpeechModel(system: phone.system)
        await model.refresh(phrase: phrase)
        await model.refresh(phrase: phrase)
        XCTAssertEqual(model.state, .notInstalled)
        XCTAssertEqual(phone.downloads, 0)
    }

    func testInstallPublishesProgressAndStartsOneDownload() async {
        let phone = Phone()
        let gate = Gate()
        phone.downloadGate = gate
        let model = SpeechModel(system: phone.system)
        let first = Task { await model.install(phrase: phrase) }
        await until { gate.waiting > 0 }
        XCTAssertEqual(model.state, .downloading(0.4))
        await model.install(phrase: phrase)
        await model.refresh(phrase: phrase)
        XCTAssertEqual(model.state, .downloading(0.4))
        gate.open()
        await first.value
        XCTAssertEqual(phone.downloads, 1)
        XCTAssertEqual(model.state, .ready)
    }

    func testAFailedDownloadCanBeTriedAgain() async {
        let phone = Phone()
        phone.downloadFails = true
        let model = SpeechModel(system: phone.system)
        await model.install(phrase: phrase)
        XCTAssertEqual(model.state, .failed)
        await model.refresh(phrase: phrase)
        XCTAssertEqual(model.state, .failed)
        phone.downloadFails = false
        await model.install(phrase: phrase)
        XCTAssertEqual(model.state, .ready)
        XCTAssertEqual(phone.downloads, 2)
    }

    func testInstallDoesNotDownloadWhereMantraCannotWork() async {
        let phone = Phone()
        phone.locale = nil
        let model = SpeechModel(system: phone.system)
        await model.install(phrase: phrase)
        XCTAssertEqual(model.state, .unsupportedLanguage)
        phone.isAvailable = false
        await model.install(phrase: phrase)
        XCTAssertEqual(model.state, .unsupportedDevice)
        XCTAssertEqual(phone.downloads, 0)
    }

    func testTheFakeInstallsFailsAndInstallsAgain() async {
        let model = FakeSpeechModel()
        await model.install(phrase: phrase)
        XCTAssertEqual(model.history, [.downloading(nil), .downloading(0.4), .ready])
        model.installFails = true
        await model.install(phrase: phrase)
        XCTAssertEqual(model.state, .failed)
        model.installFails = false
        await model.install(phrase: phrase)
        XCTAssertEqual(model.state, .ready)
    }

    func testTheFakeCanHoldItsAnswerBack() async {
        let model = FakeSpeechModel()
        model.holdsRefresh = true
        let refresh = Task { await model.refresh(phrase: phrase) }
        await until { model.refreshes > 0 }
        XCTAssertEqual(model.state, .unknown)
        model.answerRefresh()
        await refresh.value
        XCTAssertEqual(model.state, .ready)
    }
}

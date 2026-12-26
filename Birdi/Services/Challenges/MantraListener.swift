import Foundation

// Microphone to finalized text (HS-05). Stub: the listener follows.

enum MantraEvent: Equatable, Sendable {
    case heard(String)
    case final(String)
    case interrupted
    case failed
}

@MainActor
protocol MantraListening: AnyObject {
    var onEvent: ((MantraEvent) -> Void)? { get set }
    var isListening: Bool { get }
    func start(phrase: String) async
    func stop()
}

@MainActor
final class SpeechMantraListener: MantraListening {
    var onEvent: ((MantraEvent) -> Void)?
    let isListening = false
    func start(phrase: String) async {}
    func stop() {}
}

@MainActor
final class FakeMantraListener: MantraListening {
    var onEvent: ((MantraEvent) -> Void)?
    let isListening = false
    nonisolated init() {}
    func start(phrase: String) async {}
    func stop() {}
    func emit(_ event: MantraEvent) {}
}

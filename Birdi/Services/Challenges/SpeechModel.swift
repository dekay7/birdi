import Foundation

// Whether Mantra works here, and the model download. Stub: the model follows.

@MainActor
enum SpeechModel {
    static func locale(for phrase: String, current: Locale = .current) -> Locale { current }
}

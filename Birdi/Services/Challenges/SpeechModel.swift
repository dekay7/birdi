import BirdiCore
import Foundation
import Speech

// Whether Mantra works on this phone (HS-05): the device, the language and the downloaded model.

@MainActor
enum SpeechModel {
    /// The default phrase is English, whatever the device is set to. A phrase of the user's own is heard in the
    /// device language.
    static func locale(for phrase: String, current: Locale = .current) -> Locale {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed == HeavySleeperConfig.defaultPhrase ? Locale(identifier: "en_US") : current
    }

    /// The one transcriber setup, so the model that is checked and downloaded is the one that listens.
    nonisolated static func transcriber(locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(
            locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
    }
}

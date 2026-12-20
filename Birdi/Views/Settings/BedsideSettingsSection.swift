import SwiftUI

/// The three things to know before relying on Bedside Mode (SET-02, D-20): the phone stays unlocked, the
/// Guided Access tip, and keeping the phone uncovered.
enum BedsideSettingsCopy {
    static let unlocked = "Your phone stays unlocked while Bedside Mode is on. Anyone who picks it up can use it."
    static let guidedAccess =
        "Tip: turn on Guided Access in Settings under Accessibility. "
        + "Then triple-click the side button in Birdi so it stays on screen."
    static let uncovered = "Keep your phone uncovered on the nightstand so it does not get hot."
}

/// Settings, Bedside Mode: three plain paragraphs and nothing to tap (T-02-06).
struct BedsideSettingsSection: View {
    var body: some View {
        Section("Bedside Mode") {
            Text(BedsideSettingsCopy.unlocked).lineSpacing(4)
            Text(BedsideSettingsCopy.guidedAccess).lineSpacing(4)
            Text(BedsideSettingsCopy.uncovered).lineSpacing(4)
        }
    }
}

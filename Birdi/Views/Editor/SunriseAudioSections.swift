import BirdiCore
import SwiftUI

/// The plain statement of what plays only in Bedside Mode (DEC-03). It is shown under the Audio section so
/// nobody sets a pre-alarm sound and expects it to play from a locked phone.
enum BedsideModeCopy {
    static let note =
        "Sunrise and the pre-alarm sound play only in Bedside Mode, which arrives in a later update. "
        + "Your alarm tone rings either way."
    static let sunriseNote = "Sunrise plays only in Bedside Mode, which arrives in a later update."
}

/// The editor's Sunrise section (EDIT-02): on or off, how long it lasts, and the screen sunrise. It edits
/// the editor's draft, so nothing reaches the scheduler until Save.
struct SunriseSection: View {
    @Binding var draft: AlarmDraft

    var body: some View {
        Section {
            Toggle("Sunrise", isOn: $draft.sunrise.isEnabled)
            if draft.sunrise.isEnabled {
                Picker("Duration", selection: $draft.sunrise.durationMinutes) {
                    ForEach(SunriseConfig.durationOptions, id: \.self) { minutes in
                        Text("\(minutes) min").tag(minutes)
                    }
                }
                Toggle("Screen sunrise", isOn: $draft.sunrise.useScreenSunrise)
            }
        } header: {
            Text("Sunrise")
        } footer: {
            Text(BedsideModeCopy.sunriseNote)
        }
    }
}

/// The editor's Audio section (EDIT-02): the pre-alarm sound, the alarm tone from `sounds.json`, and how
/// loud the pre-alarm sound may get. Like Sunrise, it edits the draft only.
struct AudioSection: View {
    @Binding var draft: AlarmDraft
    let catalog: SoundCatalog

    var body: some View {
        Section {
            Picker("Pre-alarm sound", selection: $draft.audio.preAlarmSoundID) {
                Text("None").tag(String?.none)
                ForEach(PreAlarmLoop.ids, id: \.self) { id in
                    Text(PreAlarmLoop.title(for: id)).tag(Optional(id))
                }
            }

            Picker("Alarm tone", selection: $draft.audio.primaryAlarmSoundID) {
                ForEach(catalog.tones) { tone in
                    Text(tone.title).tag(tone.id)
                }
                // A saved tone the manifest no longer lists still needs a row, or the picker has nothing
                // to show for the current choice.
                if !catalog.tones.contains(where: { $0.id == draft.audio.primaryAlarmSoundID }) {
                    Text(PreAlarmLoop.title(for: draft.audio.primaryAlarmSoundID))
                        .tag(draft.audio.primaryAlarmSoundID)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Pre-alarm max volume")
                    Spacer()
                    Text(volumeText)
                        .foregroundStyle(.secondary)
                }
                Slider(value: volumeBinding, in: 0...1, step: 0.05)
                    .accessibilityLabel("Pre-alarm max volume")
                    .accessibilityValue(volumeText)
            }
        } header: {
            Text("Audio")
        } footer: {
            Text(BedsideModeCopy.note)
        }
    }

    private var volumeBinding: Binding<Double> {
        Binding(
            get: { Double(draft.audio.preAlarmMaxVolume) },
            set: { draft.audio.preAlarmMaxVolume = Float($0) }
        )
    }

    private var volumeText: String {
        "\(Int((Double(draft.audio.preAlarmMaxVolume) * 100).rounded()))%"
    }
}

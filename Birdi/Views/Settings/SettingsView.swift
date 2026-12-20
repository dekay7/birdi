import SwiftUI

/// Changes "Ring Alarms on This Device" and brings AlarmKit in line (SET-01).
///
/// The Settings toggle and the tests both call this, so the tested path is the one the screen uses. The
/// value is written first, then one resync runs. Rapid toggling is safe: `resyncAll` runs one pass at a
/// time and each pass reads the setting as it is when the pass starts, so the last toggle wins.
@MainActor
func applyRingSetting(_ on: Bool, services: AppServices) async {
    services.settings.ringAlarmsOnThisDevice = on
    await services.scheduler.resyncAll(reason: .settingsChange)
}

/// Settings (SET-01), opened from the gear on Alarms Home: the per-device ring switch, and a Diagnostics
/// section with the AlarmKit Lab (FND-07) and the Previews and tests screen.
struct SettingsView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Ring Alarms on This Device", isOn: ringBinding)
                } header: {
                    Text("This Device")
                } footer: {
                    Text("Turn this off on devices you do not want ringing. Your alarms stay saved.")
                }

                BedsideSettingsSection()

                Section {
                    NavigationLink("About") {
                        AboutView()
                    }
                }

                Section {
                    NavigationLink("AlarmKit Lab") {
                        AlarmKitLabScreen(services: services)
                    }
                    NavigationLink("Previews and tests") {
                        PreviewsAndTestsView()
                    }
                } header: {
                    Text("Diagnostics")
                } footer: {
                    Text("Test alarms for checking how this phone plays Birdi's sounds, and previews of the prompts and notifications Birdi shows. Not needed day to day.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    /// The switch follows the stored value at once, then the resync runs behind it.
    private var ringBinding: Binding<Bool> {
        Binding(
            get: { services.settings.ringAlarmsOnThisDevice },
            set: { newValue in
                services.settings.ringAlarmsOnThisDevice = newValue
                Task { await applyRingSetting(newValue, services: services) }
            }
        )
    }
}

/// Builds the AlarmKit Lab once per visit, so its log survives the screen redrawing.
private struct AlarmKitLabScreen: View {
    @State private var lab: AlarmKitLab

    init(services: AppServices) {
        _lab = State(initialValue: services.makeAlarmKitLab())
    }

    var body: some View {
        AlarmKitLabView(lab: lab)
    }
}

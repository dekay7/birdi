import BirdiCore
import SwiftUI

/// The editor's Wake-Up Check section (CHK-01): a toggle, off by default (D-08), and how long after the
/// alarm Birdi asks "Are you up?" (D-07, default 5 minutes). Like Sunrise and Audio it edits the draft, so
/// nothing reaches the scheduler until Save.
///
/// Notification permission is asked for the moment the toggle goes on, and not before (D-08). If the answer
/// is no, the toggle goes back off. While notifications are denied the toggle is replaced by a short note,
/// because a check the user cannot answer would only wake them a second time for nothing.
struct WakeUpCheckSection: View {
    @Binding var draft: AlarmDraft
    @Environment(AppServices.self) private var services

    var body: some View {
        let coordinator = services.wakeUpChecks!
        Section {
            if coordinator.authorization == .denied {
                Text("Wake-Up Check needs notifications. Turn them on in iOS Settings to use it.")
                    .foregroundStyle(.secondary)
            } else {
                Toggle("Wake-Up Check", isOn: $draft.wakeUpCheckEnabled)
                if draft.wakeUpCheckEnabled {
                    Picker("Check after", selection: $draft.wakeUpCheckDelayMinutes) {
                        ForEach(WakeUpCheckTiming.delayOptions, id: \.self) { minutes in
                            Text("\(minutes) min").tag(minutes)
                        }
                    }
                }
            }
        } header: {
            Text("Wake-Up Check")
        } footer: {
            Text("A few minutes after the alarm time, Birdi asks if you are up. If you do not answer, a follow-up alarm rings a minute later.")
        }
        .task {
            // The user may have changed the permission in iOS Settings since the app last looked.
            await coordinator.refreshAuthorization()
        }
        .onChange(of: draft.wakeUpCheckEnabled) { _, isOn in
            guard isOn, coordinator.authorization == .notDetermined else { return }
            Task {
                let answer = await coordinator.requestAuthorization()
                if answer == .denied {
                    draft.wakeUpCheckEnabled = false
                }
            }
        }
    }
}

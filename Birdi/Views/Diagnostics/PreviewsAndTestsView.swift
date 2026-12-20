import SwiftUI

/// Previews and tests (CHK-02, SCHED-03, SCHED-04, SCHED-07), reached from Settings, Diagnostics. It shows the
/// prompts and notifications Birdi uses with fake data, so the person does not need to set real alarms to see
/// them. Nothing on this screen changes an alarm, a record or a notice; it only talks to the preview lab.
struct PreviewsAndTestsView: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        let lab = services.previewLab
        Form {
            Section {
                Text("Nothing here changes your alarms or your history.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button("Send a test in 5 seconds") {
                    Task { await lab.sendWakeUpCheckPreview() }
                }
                if let status = lab.notificationStatus {
                    Text(status).font(.footnote)
                }
                if let response = lab.lastResponse {
                    Text(response).font(.footnote)
                }
            } header: {
                Text("Are you up? notification")
            } footer: {
                Text("After you send it, leave Birdi or lock the phone. When it arrives, press and hold it, or pull it down, to see both buttons.")
            }
        }
        .navigationTitle("Previews and tests")
        .navigationBarTitleDisplayMode(.inline)
    }
}

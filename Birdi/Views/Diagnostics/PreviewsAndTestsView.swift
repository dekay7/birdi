import BirdiCore
import SwiftUI

/// Previews and tests (CHK-02, SCHED-03, SCHED-07), reached from Settings, Diagnostics. It shows the prompts,
/// notifications and banners Birdi uses with fake data, so the person does not need to set real alarms to see
/// them. The prompt and both banners are the real views with sample words, and the two notifications are sent
/// through a seam that cannot ask for permission. Nothing on this screen changes an alarm, a record or a
/// notice; it only talks to the preview lab (guard 12 keeps this file away from everything real).
struct PreviewsAndTestsView: View {
    @Environment(AppServices.self) private var services
    @State private var showingPrompt = false
    @State private var showingActiveAlarm = false
    @State private var showingSampleNotice = false
    /// Which of the sample scheduling messages shows now, or nil when none does.
    @State private var statusIndex: Int?
    /// Built when the screen appears, so the iOS setting and the times are read again each time it opens.
    @State private var report: BackgroundRefreshReport?

    var body: some View {
        let lab = services.previewLab
        let statuses = DiagnosticsPreview.sampleScheduleStatuses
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

            Section {
                Button("Show the full-screen prompt") {
                    showingPrompt = true
                }
                if let result = lab.promptResult {
                    Text(result).font(.footnote)
                }
            } header: {
                Text("Are you up? prompt")
            } footer: {
                Text("This is the screen Birdi shows after an alarm with a Wake-Up Check rings. The buttons only close the preview.")
            }

            Section {
                Button("Show the Active Alarm screen") {
                    showingActiveAlarm = true
                }
                // Plain words and one closure: no alarm, screen brightness or sound is touched.
                .fullScreenCover(isPresented: $showingActiveAlarm) {
                    ActiveAlarmView(
                        label: "Alarm",
                        fireDate: Date(),
                        onSlideToWake: { showingActiveAlarm = false }
                    )
                    .overlay(alignment: .top) {
                        Text("Preview only. Slide to Wake just closes this screen.")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(ActiveAlarmView.ink)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.thinMaterial)
                    }
                }
            } header: {
                Text("Active Alarm")
            } footer: {
                Text("This is the screen Birdi shows when an alarm rings while Birdi is open. Nothing rings and your alarms stay as they are.")
            }

            Section {
                Button("Send a test notification now") {
                    Task { await lab.sendTimeZonePreview() }
                }
                if let status = lab.timeZoneStatus {
                    Text(status).font(.footnote)
                }
                Button(showingSampleNotice ? "Hide the sample banner" : "Show the sample banner") {
                    showingSampleNotice.toggle()
                }
                if showingSampleNotice {
                    Text(DiagnosticsPreview.sampleCaption)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TimeZoneNoticeBanner(
                        notice: lab.sampleTimeZoneNotice(),
                        locale: .autoupdatingCurrent,
                        onDismiss: { showingSampleNotice = false }
                    )
                }
            } header: {
                Text("Time zone")
            } footer: {
                Text("The notification is marked as a test. The sample banner is the one Alarms Home shows after a time zone change. Dismiss only hides the sample.")
            }

            Section {
                Button(statusIndex == nil ? "Show the first message" : "Show the next message") {
                    let next = (statusIndex ?? -1) + 1
                    statusIndex = next < statuses.count ? next : nil
                }
                if let index = statusIndex, statuses.indices.contains(index) {
                    Text(DiagnosticsPreview.sampleCaption)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("\(index + 1) of \(statuses.count)")
                        .font(.footnote)
                    ScheduleStatusBannerContent(status: statuses[index], onOpenSettings: nil)
                }
            } header: {
                Text("Scheduling banner")
            } footer: {
                Text("Steps through every message Alarms Home can show about the schedule, starting with the paused one. After the last one it hides.")
            }

            if let report {
                Section {
                    ForEach(Array(report.rows.enumerated()), id: \.offset) { _, row in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.label)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Text(row.value)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Text(report.explanation)
                        .font(.footnote)
                } header: {
                    Text("Background refresh")
                } footer: {
                    Text("These values are read when this screen opens. Close it and open it again to read them again.")
                }
            }
        }
        .navigationTitle("Previews and tests")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            report = lab.backgroundRefreshReport()
        }
        .fullScreenCover(isPresented: $showingPrompt) {
            VStack(spacing: 0) {
                Text(DiagnosticsPreview.promptPreviewBanner)
                    .font(.footnote.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.thinMaterial)
                WakeUpPromptView(
                    text: lab.promptText(),
                    onImUp: {
                        lab.promptImUpPressed()
                        showingPrompt = false
                    },
                    onNotYet: {
                        lab.promptNotYetPressed()
                        showingPrompt = false
                    }
                )
            }
        }
    }
}

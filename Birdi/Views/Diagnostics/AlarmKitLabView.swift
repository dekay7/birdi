import SwiftUI
import UIKit

/// The screen for the AlarmKit Lab (FND-07). It is a measuring tool for the person holding the phone, not a
/// product screen: each button schedules a test alarm, and the log at the bottom records what happened.
///
/// Settings gets an entry for it in plan 01-13.
struct AlarmKitLabView: View {
    let lab: AlarmKitLab

    @State private var libraryStatus: String?
    @State private var copied = false

    var body: some View {
        List {
            Section {
                ForEach(lab.variants) { variant in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(variant.title)
                            Text(variant.toneFileName ?? "system default")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Ring in 1 min") {
                            Task { await lab.scheduleTest(variant) }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } header: {
                Text("Sound variants")
            } footer: {
                Text("Lock the phone after tapping. Each alarm rings one minute later with that sound.")
            }

            Section {
                Button("Burst: 5 alarms, 2 min apart") {
                    Task { await lab.scheduleBurst() }
                }
            } header: {
                Text("Timing")
            } footer: {
                Text("Keep this screen open to measure lateness. The log shows when each alarm was first seen ringing.")
            }

            Section {
                Button("Probe alarm limit") {
                    Task { _ = await lab.probeLimit() }
                }
                .disabled(lab.isProbing)
                if let summary = lab.probeSummary {
                    Text(summary).font(.footnote)
                }
            } header: {
                Text("Limit")
            } footer: {
                Text("Schedules alarms about a year out until AlarmKit refuses one, then cancels them. Your real alarms are left alone.")
            }

            Section {
                Button("Prepare Library/Sounds copies") {
                    do {
                        try lab.prepareLibrarySounds()
                        libraryStatus = "Done"
                    } catch {
                        libraryStatus = "Failed: \(error.localizedDescription)"
                    }
                }
                if let libraryStatus {
                    Text(libraryStatus).font(.footnote)
                }
            } header: {
                Text("Library/Sounds")
            } footer: {
                Text("Run this once before ringing the two Library/Sounds variants.")
            }

            Section("Log") {
                if lab.log.isEmpty {
                    Text("Nothing yet").foregroundStyle(.secondary)
                } else {
                    ForEach(Array(lab.log.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    }
                }
            }

            Section {
                Button(copied ? "Copied" : "Copy report") {
                    UIPasteboard.general.string = lab.reportText()
                    copied = true
                }
                Button("Cancel all lab alarms", role: .destructive) {
                    Task { await lab.cancelAllLabAlarms() }
                }
            }
        }
        .navigationTitle("AlarmKit Lab")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Watch for lab alarms that start ringing while this screen is open.
            while !Task.isCancelled {
                await lab.pollLive()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

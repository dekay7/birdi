import SwiftUI

/// What Alarms Home shows with no alarms (HOME-03). The bird is an SF Symbol standing in for the mascot
/// until the real art arrives in Phase 6; the layout stays the same when the image is swapped.
struct EmptyAlarmsView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "bird")
                .font(.system(size: 72))
                .foregroundStyle(.secondary)
                .opacity(0.6)
                .accessibilityHidden(true)
            Text("No alarms yet")
                .font(.title2.weight(.semibold))
            Text("Tap + to set your first alarm.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
        .accessibilityElement(children: .combine)
    }
}

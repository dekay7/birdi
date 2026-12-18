import BirdiCore
import BirdiShared
import SwiftUI

/// One row on Alarms Home (HOME-01): the time, the repeat summary and label, and the enable toggle.
/// Tapping the text opens the editor; the toggle is its own control so the two never fight over a tap.
struct AlarmRowView: View {
    let alarm: WakeAlarm
    let onEdit: () -> Void
    @Environment(AppServices.self) private var services

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(timeText)
                        .font(.largeTitle)
                        .foregroundStyle(alarm.isEnabled ? .primary : .secondary)
                    Text("\(AlarmDraft.repeatSummary(alarm.repeatDays)), \(AlarmDraft.displayLabel(alarm.label))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Toggle("Enabled", isOn: enabledBinding)
                .labelsHidden()
                .accessibilityLabel("\(timeText), \(AlarmDraft.displayLabel(alarm.label))")
        }
    }

    /// Switching goes through the library so a pending Skip Next is cleared and the schedule follows.
    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { alarm.isEnabled },
            set: { newValue in
                Task { await services.library.setEnabled(alarm, newValue) }
            }
        )
    }

    private var timeText: String {
        let date = Calendar.current.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: Date())
            ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

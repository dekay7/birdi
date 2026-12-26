import BirdiCore
import BirdiShared
import SwiftUI

/// The Alarm Editor sheet (EDIT-01). It edits a detached `AlarmDraft` copy, never the stored alarm, so
/// Cancel costs nothing and a change that lands in the background (a one-time alarm switching itself off
/// after it rang) is only overwritten when the user actually changes something and taps Save.
struct AlarmEditorView: View {
    enum Mode {
        case create
        case edit(WakeAlarm)
    }

    private static let dayLetters = ["S", "M", "T", "W", "T", "F", "S"]
    private static let dayNames = [
        "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
    ]

    let mode: Mode
    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AlarmDraft
    @State private var isSaving = false
    @State private var confirmingDelete = false
    /// The draft as it was when the sheet opened, validated, so "nothing changed" is an exact comparison.
    private let original: AlarmDraft

    init(mode: Mode) {
        self.mode = mode
        let start: AlarmDraft
        switch mode {
        case .create: start = AlarmDraft.newAlarm()
        case .edit(let alarm): start = alarm.draft
        }
        _draft = State(initialValue: start)
        original = start.validated()
    }

    var body: some View {
        NavigationStack {
            Form {
                scheduleSection
                SunriseSection(draft: $draft)
                AudioSection(draft: $draft, catalog: services.catalog)
                HeavySleeperSection(draft: $draft)
                WakeUpCheckSection(draft: $draft)
                if case .edit = mode {
                    Section {
                        Button("Delete Alarm", role: .destructive) {
                            confirmingDelete = true
                        }
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit Alarm" : "New Alarm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(isSaving)
                }
            }
            .confirmationDialog("Delete this alarm?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete Alarm", role: .destructive) { delete() }
                Button("Keep Alarm", role: .cancel) {}
            }
        }
    }

    // MARK: Sections

    private var scheduleSection: some View {
        Section {
            DatePicker("Time", selection: timeBinding, displayedComponents: .hourAndMinute)
            dayRow
            TextField("Label", text: $draft.label)
            Toggle("Enabled", isOn: $draft.isEnabled)
        } header: {
            Text("Schedule")
        } footer: {
            Text("No days selected means a one-time alarm")
        }
    }

    /// Seven buttons, Sunday first, weekday numbers 1 to 7.
    private var dayRow: some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { weekday in
                let isOn = draft.repeatDays.contains(weekday)
                Button {
                    toggle(weekday)
                } label: {
                    Text(Self.dayLetters[weekday - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .foregroundStyle(isOn ? Color.white : Color.primary)
                        .background(isOn ? Color.accentColor : Color.secondary.opacity(0.15), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Self.dayNames[weekday - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    // MARK: Bindings and actions

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    /// The picker works with a Date; the draft stores an hour and a minute.
    private var timeBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: draft.hour, minute: draft.minute, second: 0, of: Date())
                    ?? Date()
            },
            set: { newValue in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                draft.hour = parts.hour ?? draft.hour
                draft.minute = parts.minute ?? draft.minute
            }
        )
    }

    private func toggle(_ weekday: Int) {
        if let index = draft.repeatDays.firstIndex(of: weekday) {
            draft.repeatDays.remove(at: index)
        } else {
            draft.repeatDays.append(weekday)
            draft.repeatDays.sort()
        }
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        let valid = draft.validated()
        Task {
            switch mode {
            case .create:
                await services.library.create(valid)
            case .edit(let alarm):
                // Saving without a change touches nothing: the alarm, a pending skip and the scheduled set
                // all stay as they are.
                if valid != original {
                    await services.library.update(alarm, with: valid)
                }
            }
            dismiss()
        }
    }

    private func delete() {
        guard case .edit(let alarm) = mode, !isSaving else { return }
        isSaving = true
        Task {
            await services.library.delete(alarm)
            dismiss()
        }
    }
}

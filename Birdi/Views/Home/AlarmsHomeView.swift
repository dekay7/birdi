import BirdiCore
import BirdiShared
import SwiftData
import SwiftUI

/// Which alarm the editor sheet is showing.
enum EditorRoute: Identifiable {
    case create
    case edit(WakeAlarm)

    var id: String {
        switch self {
        case .create: "new"
        case .edit(let alarm): alarm.id.uuidString
        }
    }
}

/// Alarms Home (HOME-01): every alarm in a native list, with + to add and a tap on a row to edit.
struct AlarmsHomeView: View {
    @Query private var alarms: [WakeAlarm]
    @State private var route: EditorRoute?

    var body: some View {
        List {
            ForEach(alarms, id: \.id) { alarm in
                Button {
                    route = .edit(alarm)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(timeText(for: alarm))
                            .font(.largeTitle)
                        Text("\(AlarmDraft.repeatSummary(alarm.repeatDays)), \(AlarmDraft.displayLabel(alarm.label))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .overlay {
            if alarms.isEmpty {
                ContentUnavailableView(
                    "No Alarms",
                    systemImage: "alarm",
                    description: Text("Tap + to add your first alarm.")
                )
            }
        }
        .navigationTitle("Alarms")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    route = .create
                } label: {
                    Label("Add Alarm", systemImage: "plus")
                }
            }
        }
        .sheet(item: $route) { item in
            switch item {
            case .create:
                AlarmEditorView(mode: .create)
            case .edit(let alarm):
                AlarmEditorView(mode: .edit(alarm))
            }
        }
    }

    private func timeText(for alarm: WakeAlarm) -> String {
        let date = Calendar.current.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: Date())
            ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

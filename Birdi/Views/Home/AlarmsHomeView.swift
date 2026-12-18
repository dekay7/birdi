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
    @Environment(AppServices.self) private var services
    @Query private var alarms: [WakeAlarm]
    @State private var route: EditorRoute?

    var body: some View {
        List {
            // The card acts on the soonest occurrence only (D-04), so it sits apart from the rows.
            if !alarms.isEmpty {
                Section {
                    NextAlarmCard(alarms: alarms)
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                        .listRowBackground(Color.clear)
                }
            }
            ForEach(orderedAlarms, id: \.id) { alarm in
                AlarmRowView(alarm: alarm) { route = .edit(alarm) }
            }
            .onDelete(perform: delete)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            ScheduleStatusBanner()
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

    /// Hour, minute, label and id, so switching an alarm on or off never moves its row.
    private var orderedAlarms: [WakeAlarm] {
        alarmListOrder(alarms) { AlarmListKey(hour: $0.hour, minute: $0.minute, label: $0.label, id: $0.id) }
    }

    private func delete(at offsets: IndexSet) {
        let ordered = orderedAlarms
        let doomed = offsets.map { ordered[$0] }
        Task {
            for alarm in doomed {
                await services.library.delete(alarm)
            }
        }
    }
}

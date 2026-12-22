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

/// Alarms Home (HOME-01): every alarm in a native list, with + to add and a tap on a row to edit. Above the
/// list sits the Next Alarm card (HOME-02), and with no alarms the list gives way to an empty state
/// (HOME-03). The gear opens Settings (SET-01).
struct AlarmsHomeView: View {
    @Environment(AppServices.self) private var services
    @Query private var alarms: [WakeAlarm]
    @State private var route: EditorRoute?
    @State private var showingSettings = false

    var body: some View {
        Group {
            if alarms.isEmpty {
                EmptyAlarmsView()
            } else {
                list
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                ScheduleStatusBanner()
                WakeUpCheckNoticesView()
                TimeZoneNoticeView()
                BedsideNoticeView()
            }
        }
        .navigationTitle("Alarms")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showingSettings = true
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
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
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        // The "Are you up?" cover sits on the app root above both sheets and waits until neither is open, so
        // an unsaved editor draft is never closed from under the user. This view only reports.
        .onChange(of: sheetIsOpen, initial: true) { _, open in
            services.wakeUpPrompts.setHomeSheetOpen(open)
        }
    }

    private var sheetIsOpen: Bool {
        route != nil || showingSettings
    }

    private var list: some View {
        List {
            // The card acts on the soonest occurrence only (D-04), so it sits apart from the rows.
            Section {
                NextAlarmCard(alarms: alarms)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
            }
            ForEach(orderedAlarms, id: \.id) { alarm in
                AlarmRowView(alarm: alarm) { route = .edit(alarm) }
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        skipButton(for: alarm)
                    }
                    .contextMenu {
                        skipButton(for: alarm)
                    }
            }
            .onDelete(perform: delete)
        }
    }

    // MARK: Row skip actions (ACT-01, D-04)

    /// What a row offers right now: Skip Next (or Skip for a one-time alarm), Undo Skip while a skip is
    /// pending, or nothing when the alarm is off.
    private enum SkipChoice {
        case skip(title: String)
        case undo
    }

    private func skipChoice(for alarm: WakeAlarm) -> SkipChoice? {
        let now = services.scheduler.now()
        let spec = alarm.spec
        if let skipped = spec.skippedOccurrence, skipped > now {
            return .undo
        }
        if canSkipNext(spec, now: now) {
            return .skip(title: spec.isOneTime ? "Skip" : "Skip Next")
        }
        return nil
    }

    @ViewBuilder
    private func skipButton(for alarm: WakeAlarm) -> some View {
        switch skipChoice(for: alarm) {
        case .skip(let title):
            Button(title, systemImage: "forward.end") {
                Task { await services.library.skipNext(alarm) }
            }
            .tint(.orange)
        case .undo:
            Button("Undo Skip", systemImage: "arrow.uturn.backward") {
                Task { await services.library.undoSkip(alarm) }
            }
            .tint(.blue)
        case nil:
            EmptyView()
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

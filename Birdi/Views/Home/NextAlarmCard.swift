import BirdiCore
import BirdiShared
import SwiftUI

/// The Next Alarm card at the top of Alarms Home (HOME-02): when the next ring is, its label, when the
/// sunrise starts, and the quick actions Skip Next, Undo and I'm Up (ACT-01, ACT-02).
///
/// It acts on the single soonest occurrence only (D-04). Every button calls the tested `AlarmLibrary`
/// method, which saves and resyncs; the card keeps no scheduling rules of its own, so what it offers always
/// follows `NextAlarmCardModel`.
struct NextAlarmCard: View {
    let alarms: [WakeAlarm]
    @Environment(AppServices.self) private var services

    var body: some View {
        // A 30 second tick so the I'm Up button appears when its window opens without the user touching
        // the screen, and the card moves on to the next ring once this one has passed.
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            if let model = currentModel() {
                card(model)
            }
        }
        .modifier(BedsideEntryAlerts())
    }

    // MARK: Content

    private func card(_ model: NextAlarmCardModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Next alarm")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(model.timeText)
                .font(.system(size: 40, weight: .semibold, design: .rounded))
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            if model.upcomingAlarmID != nil {
                Text(model.label)
                    .font(.headline)
            }
            if let sunrise = model.sunriseText {
                Label(sunrise, systemImage: "sunrise")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if model.showsImUp, let alarm = alarm(model.upcomingAlarmID), let fireDate = model.upcomingFireDate {
                Button {
                    Task { _ = await services.library.imUp(alarm, occurrence: fireDate) }
                } label: {
                    Text("I'm Up (Turn Off Alarm)")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }

            if let alarmID = model.upcomingAlarmID, let fireDate = model.upcomingFireDate {
                bedsideRow(model, alarmID: alarmID, fireDate: fireDate)
            }

            if model.upcomingAlarmID != nil {
                skipRow(model)
            }

            if let skipped = model.skippedText, let skippedAlarm = alarm(model.skippedAlarmID) {
                HStack {
                    Text(skipped)
                        .font(.subheadline)
                    Spacer()
                    Button("Undo") {
                        Task { await services.library.undoSkip(skippedAlarm) }
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    /// Starts Bedside Mode for the next alarm at once, even when it is hours away (BED-01, D-04). It is off, with
    /// the reason underneath, when this device will not ring.
    private func bedsideRow(_ model: NextAlarmCardModel, alarmID: UUID, fireDate: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                services.bedside.requestStart(alarmID: alarmID, fireDate: fireDate)
            } label: {
                Label(BedsideText.startButtonTitle, systemImage: "moon.stars")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(!model.canStartBedside)
            .accessibilityHint(model.bedsideHint)

            // VoiceOver reads the same words as the button's hint, so the visible line stays out of its way.
            Text(model.bedsideHint)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    private func skipRow(_ model: NextAlarmCardModel) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button("Skip Next") {
                if let alarm = alarm(model.upcomingAlarmID) {
                    Task { await services.library.skipNext(alarm) }
                }
            }
            .buttonStyle(.bordered)
            .disabled(!model.canSkip)

            if let hint = model.skipHint {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: State

    /// The model for this moment, judged against the scheduler's clock so a tap is checked against the same
    /// time the library will use.
    private func currentModel() -> NextAlarmCardModel? {
        var labels: [UUID: String] = [:]
        for alarm in alarms where labels[alarm.id] == nil {
            labels[alarm.id] = alarm.label
        }
        return NextAlarmCardModel.make(
            alarms: alarms.map(\.spec),
            labels: labels,
            now: services.scheduler.now(),
            calendar: services.scheduler.calendar(),
            locale: .autoupdatingCurrent,
            handled: services.recorder.handledOccurrences(),
            ringsOnThisDevice: services.settings.ringAlarmsOnThisDevice,
            // Denied is the only state that blocks: before the first request there is nothing to refuse yet.
            alarmsAuthorized: services.scheduler.authorization != .denied
        )
    }

    private func alarm(_ id: UUID?) -> WakeAlarm? {
        guard let id else { return nil }
        return alarms.first { $0.id == id }
    }
}

/// The alerts that can stand between Start Bedside Mode and Bedside Mode, one at a time (D-07, D-15). The
/// coordinator decides which to show and in what order; this only shows it and reports the answer.
private struct BedsideEntryAlerts: ViewModifier {
    @Environment(AppServices.self) private var services
    /// The alert on screen. It trails the coordinator by a moment, so one alert has closed before the next one
    /// opens. Closing an alert only clears this, so it can never drop a start the person just confirmed.
    @State private var shown: BedsideEntryGate?

    func body(content: Content) -> some View {
        content
            .alert(
                shown.map(BedsideEntryText.title(for:)) ?? "",
                isPresented: Binding(get: { shown != nil }, set: { if !$0 { shown = nil } }),
                presenting: shown
            ) { gate in
                buttons(for: gate)
            } message: { gate in
                Text(BedsideEntryText.message(for: gate))
            }
            .task(id: services.bedside.entryAlert) {
                let next = services.bedside.entryAlert
                if next != nil {
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled else { return }
                }
                shown = next
            }
    }

    @ViewBuilder
    private func buttons(for gate: BedsideEntryGate) -> some View {
        switch gate {
        case .refuseLowBattery:
            Button(BedsideEntryText.closeAlertTitle, role: .cancel) {
                services.bedside.cancelEntryAlert()
            }
        case .warnUnplugged:
            Button(BedsideEntryText.startTitle) {
                services.bedside.confirmEntryAlert()
            }
            .keyboardShortcut(.defaultAction)
            Button(BedsideEntryText.dontStartTitle, role: .cancel) {
                services.bedside.cancelEntryAlert()
            }
        case .warnLowVolume:
            Button(BedsideEntryText.startTitle) {
                services.bedside.confirmEntryAlert()
            }
        }
    }
}

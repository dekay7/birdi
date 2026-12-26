import AVFoundation
import AudioToolbox
import BirdiCore
import BirdiShared
import Foundation
import Observation
import UIKit

/// One sound the lab can ring a test alarm with. `toneFileName` is exactly what is handed to AlarmKit's
/// `.named(...)`, so the lab can try names with and without an extension, bundled files, and files in
/// Library/Sounds. `nil` means the system default sound.
struct LabSoundVariant: Identifiable, Equatable {
    var id: String
    var title: String
    var toneFileName: String?
}

enum AlarmKitLabError: Error, LocalizedError {
    case audio(String)

    var errorDescription: String? {
        switch self {
        case .audio(let message): return message
        }
    }
}

/// The AlarmKit Lab (FND-07): schedules test alarms so a person with a real phone can measure what AlarmKit
/// does with tone formats, tone length, tone location, timing and the alarm limit. Nothing here is a
/// product feature; the findings feed Phase 2 tone work.
///
/// The lab shares AlarmKit's alarm budget and ID space with real alarms, so it is built to leave them alone
/// (T-01-28, T-01-29):
///
/// - Every alarm it schedules is recorded in `LabRegistry`, which is separate from the scheduler's
///   occurrence store. The scheduler's `orphanExclusions` returns the registry IDs, so a resync does not
///   cancel a lab alarm as an orphan.
/// - It cancels only IDs it created itself: the registry entries, or the probe alarms of the running probe.
/// - It never reads or writes the occurrence store and never calls the scheduler.
@MainActor
@Observable
final class AlarmKitLab {
    /// File names written into Library/Sounds by `prepareLibrarySounds()`.
    static let libraryCAFName = "lab_libsounds.caf"
    static let libraryAACName = "lab_aac.m4a"

    /// The sounds the lab offers, in display order.
    private(set) var variants: [LabSoundVariant]
    /// Timestamped lines, oldest first. Included whole in `reportText()`.
    private(set) var log: [String] = []
    /// The result of the last limit probe, for the view.
    private(set) var probeSummary: String?
    private(set) var isProbing = false
    /// When on, `pollLive()` stops older alerting lab alarms so only the newest keeps ringing (P3).
    var stopsOlderAlerts = false
    private(set) var isRunningCancelProbe = false
    /// True while a probe needs the Lab screen to stay open so iOS does not suspend Birdi.
    var needsScreenAwake: Bool {
        stopsOlderAlerts || isRunningCancelProbe
    }

    @ObservationIgnored private let engine: any AlarmEngine
    @ObservationIgnored private let registry: LabRegistry
    @ObservationIgnored private let catalog: SoundCatalog
    @ObservationIgnored private let realScheduledCount: () -> Int
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let bundle: Bundle
    @ObservationIgnored private let libraryDirectory: URL?
    @ObservationIgnored private let sleep: @Sendable (TimeInterval) async -> Void
    /// Lab alarm IDs already seen alerting, so each one is logged once.
    @ObservationIgnored private var observedAlerting: Set<UUID> = []
    /// Probe IDs cancelled on time in this visit, mapped to their labels, to report any ring that came anyway.
    @ObservationIgnored private var cancelledProbes: [UUID: String] = [:]

    /// `realScheduledCount` says how many real Birdi alarms are scheduled, for the limit report. `bundle` and
    /// `libraryDirectory` default to the app bundle and the app's Library folder; tests pass their own.
    init(
        engine: any AlarmEngine,
        registry: LabRegistry,
        catalog: SoundCatalog,
        realScheduledCount: @escaping () -> Int,
        now: @escaping () -> Date = { Date() },
        bundle: Bundle = .main,
        libraryDirectory: URL? = nil,
        sleep: @escaping @Sendable (TimeInterval) async -> Void = { seconds in
            try? await Task.sleep(for: .seconds(seconds))
        }
    ) {
        self.engine = engine
        self.registry = registry
        self.catalog = catalog
        self.realScheduledCount = realScheduledCount
        self.now = now
        self.bundle = bundle
        self.libraryDirectory = libraryDirectory
        self.sleep = sleep
        self.variants = Self.makeVariants(catalog: catalog)
    }

    // MARK: Variants

    private static func makeVariants(catalog: SoundCatalog) -> [LabSoundVariant] {
        var result = catalog.sounds
            .filter { $0.kind == .spike }
            .map { LabSoundVariant(id: $0.id, title: $0.title, toneFileName: $0.file) }

        // The shipping tone, named with and without its extension, to learn which spelling AlarmKit finds.
        if let chime = catalog.sounds.first(where: { $0.id == "crisp_chime" && $0.kind == .tone }) {
            result.append(
                LabSoundVariant(id: "crisp_chime", title: "Crisp Chime (bundled, with extension)", toneFileName: chime.file)
            )
            result.append(
                LabSoundVariant(
                    id: "crisp_chime_no_extension",
                    title: "Crisp Chime (bundled, no extension)",
                    toneFileName: (chime.file as NSString).deletingPathExtension
                )
            )
        }

        result.append(
            LabSoundVariant(
                id: "lab_libsounds",
                title: "Library/Sounds little-endian CAF",
                toneFileName: libraryCAFName
            )
        )
        result.append(
            LabSoundVariant(id: "lab_aac", title: "Library/Sounds AAC m4a", toneFileName: libraryAACName)
        )
        result.append(LabSoundVariant(id: "system_default", title: "System default", toneFileName: nil))
        return result
    }

    // MARK: Scheduling

    /// Schedules one test alarm `inSeconds` from now with the variant's sound.
    func scheduleTest(_ variant: LabSoundVariant, inSeconds: Int = 60) async {
        guard await ensureAuthorized() else { return }
        if let name = variant.toneFileName, name.hasPrefix("lab_"), !librarySoundExists(name) {
            note("Warning: \(name) is not in Library/Sounds yet. Run Prepare Library/Sounds copies first.")
        }
        let fireDate = now().addingTimeInterval(TimeInterval(inSeconds))
        await scheduleLabAlarm(
            label: variant.title,
            toneFileName: variant.toneFileName,
            fireDate: fireDate
        )
    }

    /// Schedules `count` alarms with the bundled crisp_chime, `spacingMinutes` apart, starting one spacing
    /// from now. It shows whether AlarmKit rings every one of a quick series on time.
    func scheduleBurst(count: Int = 5, spacingMinutes: Int = 2) async {
        guard count > 0, spacingMinutes > 0 else { return }
        guard await ensureAuthorized() else { return }
        let tone = catalog.alarmToneFileName(for: "crisp_chime")
        let start = now()
        for index in 1...count {
            let fireDate = start.addingTimeInterval(TimeInterval(index * spacingMinutes * 60))
            await scheduleLabAlarm(label: "Burst \(index) of \(count)", toneFileName: tone, fireDate: fireDate)
        }
    }

    /// Schedules one lab alarm per lead (at +60 s, +120 s, +180 s, ...), cancels each `lead` seconds before
    /// its fire time, and stays active for 30 s after the last alarm to catch late rings. A cancel that runs
    /// more than 1 s past its target time is logged as not measured and left out of the late-ring check.
    func scheduleCancelProbe(leads: [Int] = [10, 5, 2]) async {
        guard !leads.isEmpty else { return }
        guard await ensureAuthorized() else { return }
        isRunningCancelProbe = true
        defer { isRunningCancelProbe = false }

        let tone = catalog.alarmToneFileName(for: "crisp_chime")
        let start = now()
        var probes: [(id: UUID, lead: Int, label: String, fireDate: Date)] = []

        for (index, lead) in leads.enumerated() {
            let fireDate = start.addingTimeInterval(TimeInterval((index + 1) * 60))
            let label = "Cancel probe (\(lead) s lead)"
            if let id = await scheduleLabAlarm(label: label, toneFileName: tone, fireDate: fireDate) {
                probes.append((id: id, lead: lead, label: label, fireDate: fireDate))
            }
        }
        guard !probes.isEmpty else { return }

        let ordered = probes.sorted { $0.fireDate < $1.fireDate }
        var unremoved = ordered

        func removeExpiredEntries(at current: Date) {
            unremoved.removeAll { probe in
                guard current >= probe.fireDate.addingTimeInterval(30) else { return false }
                registry.remove(probe.id)
                return true
            }
        }

        for probe in ordered {
            let target = probe.fireDate.addingTimeInterval(-TimeInterval(probe.lead))
            let wait = max(0, target.timeIntervalSince(now()))
            if wait > 0 {
                await sleep(wait)
            }
            let woke = now()
            removeExpiredEntries(at: woke)
            let lateness = woke.timeIntervalSince(target)
            await engine.cancel(id: probe.id)
            if lateness > 1 {
                note(
                    "\(probe.label): not measured: Birdi was not running (late by \(Int(lateness.rounded())) s)"
                )
            } else {
                cancelledProbes[probe.id] = probe.label
                note("\(probe.label): cancelled \(probe.lead) s before \(Self.clockString(probe.fireDate))")
            }
        }

        if let last = ordered.last {
            let tailEnd = last.fireDate.addingTimeInterval(30)
            let tailWait = max(0, tailEnd.timeIntervalSince(now()))
            if tailWait > 0 {
                await sleep(tailWait)
            }
        }
        for probe in unremoved {
            registry.remove(probe.id)
        }
    }

    /// Schedules probe alarms about a year out until AlarmKit refuses one or `maxProbe` is reached, then
    /// cancels every probe alarm it created. Returns how many probe alarms were accepted.
    ///
    /// Probe IDs go into the registry before they are scheduled, so a resync that runs mid-probe leaves them
    /// alone. Nothing but those IDs is ever cancelled. While the probe runs the real alarms share the same
    /// budget, so a resync in that window can briefly see AlarmKit's limit; the scheduler reschedules what
    /// it missed once the probe alarms are gone.
    func probeLimit(maxProbe: Int = 200) async -> Int {
        guard await ensureAuthorized() else { return 0 }
        isProbing = true
        defer { isProbing = false }

        let alreadyScheduled = registry.all().count
        let base = now().addingTimeInterval(365 * 24 * 60 * 60)
        var created: [UUID] = []
        var hitLimit = false

        for index in 0..<max(0, maxProbe) {
            let id = UUID()
            let fireDate = base.addingTimeInterval(TimeInterval(index * 60))
            registry.add(LabEntry(id: id, variant: "Limit probe", scheduledFor: fireDate))
            let request = EngineAlarmRequest(
                fireDate: fireDate,
                title: "Lab: limit probe \(index + 1)",
                toneFileName: nil,
                metadata: BirdiAlarmMetadata(label: "Lab")
            )
            do {
                try await engine.schedule(id: id, request: request)
                created.append(id)
            } catch AlarmEngineError.maximumLimitReached {
                registry.remove(id)
                hitLimit = true
                break
            } catch {
                registry.remove(id)
                note("Limit probe stopped by an error after \(created.count) alarms: \(error)")
                break
            }
        }

        for id in created {
            await engine.cancel(id: id)
            registry.remove(id)
        }

        let birdi = realScheduledCount()
        if hitLimit {
            let labTotal = created.count + alreadyScheduled
            let summary = "Limit reached after \(labTotal) lab alarms with \(birdi) Birdi alarms scheduled (\(labTotal + birdi) total)"
            note(summary)
            probeSummary = summary
        } else {
            let summary = "No limit reached after \(created.count) probe alarms with \(birdi) Birdi alarms scheduled"
            note(summary)
            probeSummary = summary
        }
        note("Cancelled \(created.count) probe alarms")
        return created.count
    }

    /// Cancels every alarm in the lab registry and nothing else.
    func cancelAllLabAlarms() async {
        let entries = registry.all()
        for entry in entries {
            await engine.cancel(id: entry.id)
            registry.remove(entry.id)
        }
        observedAlerting.removeAll()
        note("Cancelled \(entries.count) lab alarms")
    }

    // MARK: Observing

    /// Looks at AlarmKit's live alarms and logs the first time each lab alarm is seen alerting, with how
    /// many seconds after its scheduled time that was. The lab calls this about once a second while open, so
    /// the time is accurate to roughly a second, and only for alarms that ring while the screen is open.
    func pollLive() async {
        let live = await engine.liveAlarms()
        let entries = Dictionary(registry.all().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var alertingLabEntries: [LabEntry] = []

        for alarm in live where alarm.state == .alerting {
            if let entry = entries[alarm.id] {
                alertingLabEntries.append(entry)
            }
            if let label = cancelledProbes[alarm.id] {
                if !observedAlerting.contains(alarm.id) {
                    observedAlerting.insert(alarm.id)
                    note("\(label): rang although it was cancelled")
                }
                continue
            }
            guard let entry = entries[alarm.id], !observedAlerting.contains(alarm.id) else { continue }
            observedAlerting.insert(alarm.id)
            let observed = now()
            let lateness = Int(observed.timeIntervalSince(entry.scheduledFor).rounded())
            note(
                "\(entry.variant): alerting first seen at \(Self.clockString(observed)), scheduled for "
                    + "\(Self.clockString(entry.scheduledFor)), late by \(lateness) s"
            )
        }

        if stopsOlderAlerts, alertingLabEntries.count > 1 {
            let newest = alertingLabEntries.max { $0.scheduledFor < $1.scheduledFor }
            for entry in alertingLabEntries where entry.id != newest?.id {
                await engine.stop(id: entry.id)
                note("Stopped older lab alarm \(entry.variant)")
            }
        }
    }

    // MARK: Library/Sounds

    /// Puts two sound files in Library/Sounds, where some reports say AlarmKit looks for custom tones: a
    /// copy of the bundled little-endian CAF, and an AAC .m4a encoded here from the bundled crisp_chime.
    /// A source file that is not in the bundle is logged and skipped.
    func prepareLibrarySounds() throws {
        let fileManager = FileManager.default
        let library: URL
        if let libraryDirectory {
            library = libraryDirectory
        } else {
            library = try fileManager.url(for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        }
        let sounds = library.appendingPathComponent("Sounds", isDirectory: true)
        try fileManager.createDirectory(at: sounds, withIntermediateDirectories: true)

        if let source = bundle.url(forResource: "spike_le_20s", withExtension: "caf") {
            let destination = sounds.appendingPathComponent(Self.libraryCAFName)
            try? fileManager.removeItem(at: destination)
            try fileManager.copyItem(at: source, to: destination)
            note("Copied spike_le_20s.caf to Library/Sounds/\(Self.libraryCAFName)")
        } else {
            note("spike_le_20s.caf is not in the app bundle, so \(Self.libraryCAFName) was skipped")
        }

        if let source = bundle.url(forResource: "crisp_chime", withExtension: "caf") {
            let destination = sounds.appendingPathComponent(Self.libraryAACName)
            try Self.writeAAC(from: source, to: destination)
            note("Encoded crisp_chime.caf to AAC as Library/Sounds/\(Self.libraryAACName)")
        } else {
            note("crisp_chime.caf is not in the app bundle, so \(Self.libraryAACName) was skipped")
        }
    }

    /// Reads the whole source file, resamples it to 44.1 kHz mono and writes it as AAC. The resampling is a
    /// plain linear interpolation, which is good enough for a test tone and avoids a converter callback.
    nonisolated static func writeAAC(from source: URL, to destination: URL) throws {
        let input = try AVAudioFile(forReading: source)
        let inFormat = input.processingFormat
        let frameCount = AVAudioFrameCount(input.length)
        guard
            frameCount > 0,
            let inBuffer = AVAudioPCMBuffer(pcmFormat: inFormat, frameCapacity: frameCount)
        else {
            throw AlarmKitLabError.audio("The source tone is empty or could not be read")
        }
        try input.read(into: inBuffer)
        guard let samples = inBuffer.floatChannelData?[0] else {
            throw AlarmKitLabError.audio("The source tone has no float samples")
        }

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64_000,
        ]
        try? FileManager.default.removeItem(at: destination)
        let output = try AVAudioFile(forWriting: destination, settings: settings)
        let outFormat = output.processingFormat
        let ratio = outFormat.sampleRate / inFormat.sampleRate
        let outFrames = AVAudioFrameCount(Double(frameCount) * ratio)
        guard
            let outBuffer = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: outFrames),
            let out = outBuffer.floatChannelData?[0]
        else {
            throw AlarmKitLabError.audio("Could not allocate the AAC output buffer")
        }

        let last = Int(frameCount) - 1
        for index in 0..<Int(outFrames) {
            let position = Double(index) / ratio
            let lower = min(Int(position), last)
            let upper = min(lower + 1, last)
            let fraction = Float(position - Double(lower))
            out[index] = samples[lower] * (1 - fraction) + samples[upper] * fraction
        }
        outBuffer.frameLength = outFrames
        try output.write(from: outBuffer)
    }

    // MARK: Report

    /// Plain text a person can paste into a message: device model, iOS version, then the log.
    func reportText() -> String {
        var lines = [
            "Birdi AlarmKit Lab report",
            "Device model: \(Self.deviceModel())",
            "iOS version: \(UIDevice.current.systemVersion)",
            "Report time: \(Self.clockString(now()))",
            "Birdi alarms scheduled: \(realScheduledCount())",
            "Lab alarms scheduled: \(registry.all().count)",
            "",
            "Log:",
        ]
        lines.append(contentsOf: log)
        return lines.joined(separator: "\n")
    }

    /// Hours, minutes and seconds in the given time zone, for log lines.
    nonisolated static func clockString(_ date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    private static func deviceModel() -> String {
        var info = utsname()
        uname(&info)
        let machine = withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        let identifier = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? machine
        return "\(identifier) (\(UIDevice.current.model))"
    }

    // MARK: Helpers

    private func note(_ text: String) {
        log.append("[\(Self.clockString(now()))] \(text)")
    }

    /// Asks for permission when it has not been asked yet. Without it nothing can be scheduled.
    private func ensureAuthorized() async -> Bool {
        var state = engine.authorization
        if state == .notDetermined {
            state = await engine.requestAuthorization()
        }
        guard state == .authorized else {
            note("AlarmKit permission is \(state), so nothing was scheduled")
            return false
        }
        return true
    }

    @discardableResult
    private func scheduleLabAlarm(label: String, toneFileName: String?, fireDate: Date) async -> UUID? {
        let id = UUID()
        // Register before scheduling, so a resync that runs in between already knows the ID.
        registry.add(LabEntry(id: id, variant: label, scheduledFor: fireDate))
        let request = EngineAlarmRequest(
            fireDate: fireDate,
            title: "Lab: \(label)",
            toneFileName: toneFileName,
            metadata: BirdiAlarmMetadata(label: "Lab")
        )
        do {
            try await engine.schedule(id: id, request: request)
            note(
                "Scheduled \(label) for \(Self.clockString(fireDate)) with tone \(toneFileName ?? "system default")"
            )
            return id
        } catch {
            registry.remove(id)
            note("FAILED to schedule \(label): \(error)")
            return nil
        }
    }

    private func librarySoundExists(_ name: String) -> Bool {
        let library: URL?
        if let libraryDirectory {
            library = libraryDirectory
        } else {
            library = try? FileManager.default.url(
                for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: false
            )
        }
        guard let library else { return false }
        return FileManager.default.fileExists(
            atPath: library.appendingPathComponent("Sounds").appendingPathComponent(name).path
        )
    }
}

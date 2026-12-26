import AVFoundation
import BirdiShared
import SwiftData
import UIKit
import XCTest

@testable import Birdi

/// The AlarmKit Lab against a fake engine (FND-07, T-01-28, T-01-29). The scheduler is built the same way
/// plan 01-09's tests build it, without AppServices.
@MainActor
final class AlarmKitLabTests: XCTestCase {
    static let labCatalog = SoundCatalog(
        schemaVersion: 1,
        sounds: [
            SoundEntry(id: "crisp_chime", file: "crisp_chime.caf", kind: .tone, title: "Crisp Chime"),
            SoundEntry(id: "soft_bell", file: "soft_bell.caf", kind: .tone, title: "Soft Bell"),
            SoundEntry(id: "spike_le_20s", file: "spike_le_20s.caf", kind: .spike, title: "Spike: little-endian CAF 20 s"),
            SoundEntry(id: "spike_be_45s", file: "spike_be_45s.caf", kind: .spike, title: "Spike: big-endian CAF 45 s"),
        ]
    )

    private struct Rig {
        let h: SchedulerHarness
        let registry: LabRegistry
        let lab: AlarmKitLab
        let libraryDirectory: URL
    }

    /// A lab on the harness's engine. The scheduler gets the lab's exclusions unless asked not to.
    private func makeRig(
        withExclusions: Bool = true,
        authorization: EngineAuthorization = .authorized,
        sleep: @escaping @Sendable (TimeInterval) async -> Void = { _ in }
    ) throws -> Rig {
        let h = try SchedulerHarness(authorization: authorization)
        let registry = LabRegistry(defaults: h.defaults)
        if withExclusions {
            h.scheduler.orphanExclusions = { registry.ids }
        }
        let clock = h.clock
        let scheduler = h.scheduler
        let libraryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("birdi-lab-tests-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: libraryDirectory) }
        let lab = AlarmKitLab(
            engine: h.engine,
            registry: registry,
            catalog: Self.labCatalog,
            realScheduledCount: { scheduler.scheduledEntries().count },
            now: { clock.now },
            libraryDirectory: libraryDirectory,
            sleep: sleep
        )
        return Rig(h: h, registry: registry, lab: lab, libraryDirectory: libraryDirectory)
    }

    @MainActor
    private final class ProbeSleeper {
        var calls: [TimeInterval] = []
        var awakeSamples: [Bool] = []
        var registryCounts: [Int] = []
        var onSleep: ((TimeInterval) -> Void)?
    }

    private func variant(_ rig: Rig, id: String) throws -> LabSoundVariant {
        try XCTUnwrap(rig.lab.variants.first { $0.id == id }, "no variant \(id)")
    }

    // MARK: Tracer

    func testTracerScheduleTestAddsOneLabAlarmAndOneRegistryEntryAndLeavesTheStoreAlone() async throws {
        let rig = try makeRig()
        let chime = try variant(rig, id: "crisp_chime")

        await rig.lab.scheduleTest(chime)

        XCTAssertEqual(rig.h.engine.scheduled.count, 1)
        let (id, request) = try XCTUnwrap(rig.h.engine.scheduled.first)
        XCTAssertEqual(request.title, "Lab: \(chime.title)")
        XCTAssertEqual(request.fireDate, rig.h.clock.now.addingTimeInterval(60))
        XCTAssertEqual(request.toneFileName, "crisp_chime.caf")
        XCTAssertEqual(request.metadata.label, "Lab")

        let entries = rig.registry.all()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.id, id)
        XCTAssertEqual(entries.first?.variant, chime.title)
        XCTAssertEqual(entries.first?.scheduledFor, request.fireDate)

        // The scheduled time is logged to the second, and the occurrence store never hears about it.
        let expectedTime = AlarmKitLab.clockString(request.fireDate)
        XCTAssertTrue(rig.lab.log.last?.contains("Scheduled \(chime.title) for \(expectedTime)") == true, "\(rig.lab.log)")
        XCTAssertTrue(rig.h.store.load().isEmpty)
    }

    func testResyncKeepsTheLabAlarmWhenOrphanExclusionsReturnsTheRegistry() async throws {
        let rig = try makeRig(withExclusions: true)
        try rig.h.insertAlarm()
        await rig.h.scheduler.resyncAll(reason: .launch)
        XCTAssertEqual(rig.h.engine.scheduled.count, 10)

        await rig.lab.scheduleTest(try variant(rig, id: "crisp_chime"))
        let labID = try XCTUnwrap(rig.registry.all().first?.id)
        XCTAssertEqual(rig.h.engine.scheduled.count, 11)

        await rig.h.scheduler.resyncAll(reason: .foreground)

        XCTAssertNotNil(rig.h.engine.scheduled[labID], "resync cancelled a lab alarm")
        XCTAssertFalse(rig.h.engine.cancelledIDs.contains(labID))
        XCTAssertEqual(rig.h.engine.scheduled.count, 11)
        XCTAssertFalse(rig.h.store.load().contains { $0.alarmKitID == labID })
    }

    func testWithoutTheExclusionResyncWouldCancelTheLabAlarm() async throws {
        let rig = try makeRig(withExclusions: false)
        try rig.h.insertAlarm()
        await rig.h.scheduler.resyncAll(reason: .launch)

        await rig.lab.scheduleTest(try variant(rig, id: "crisp_chime"))
        let labID = try XCTUnwrap(rig.registry.all().first?.id)

        await rig.h.scheduler.resyncAll(reason: .foreground)

        XCTAssertNil(rig.h.engine.scheduled[labID], "this is what the exclusion protects against")
        XCTAssertTrue(rig.h.engine.cancelledIDs.contains(labID))
    }

    func testCancelAllLabAlarmsRemovesEveryLabAlarmAndLeavesRealAlarmsAndTheStoreUnchanged() async throws {
        let rig = try makeRig()
        try rig.h.insertAlarm()
        await rig.h.scheduler.resyncAll(reason: .launch)
        let realIDs = Set(rig.h.engine.scheduled.keys)
        let storeBefore = rig.h.store.load()
        XCTAssertEqual(realIDs.count, 10)

        await rig.lab.scheduleTest(try variant(rig, id: "crisp_chime"))
        await rig.lab.scheduleTest(try variant(rig, id: "system_default"))
        await rig.lab.scheduleBurst()
        let labIDs = rig.registry.ids
        XCTAssertEqual(labIDs.count, 7)
        XCTAssertEqual(rig.h.engine.scheduled.count, 17)

        await rig.lab.cancelAllLabAlarms()

        XCTAssertTrue(rig.registry.all().isEmpty)
        XCTAssertEqual(Set(rig.h.engine.scheduled.keys), realIDs)
        XCTAssertEqual(rig.h.store.load(), storeBefore)
        XCTAssertEqual(Set(rig.h.engine.cancelledIDs), labIDs, "only lab IDs may be cancelled")
        XCTAssertNil(rig.h.scheduler.lastIssue)
    }

    func testProbeLimitCountsHowManyMoreAlarmsFitThenCancelsEveryProbeAlarm() async throws {
        let rig = try makeRig()
        try rig.h.insertAlarm()
        await rig.h.scheduler.resyncAll(reason: .launch)
        let realIDs = Set(rig.h.engine.scheduled.keys)
        let storeBefore = rig.h.store.load()
        XCTAssertEqual(realIDs.count, 10)
        rig.h.engine.limit = 64

        let accepted = await rig.lab.probeLimit()

        XCTAssertEqual(accepted, 54)
        XCTAssertTrue(
            rig.lab.log.contains { $0.hasSuffix("Limit reached after 54 lab alarms with 10 Birdi alarms scheduled (64 total)") },
            "\(rig.lab.log)"
        )
        XCTAssertEqual(rig.lab.probeSummary, "Limit reached after 54 lab alarms with 10 Birdi alarms scheduled (64 total)")
        XCTAssertEqual(Set(rig.h.engine.scheduled.keys), realIDs, "a probe alarm was left behind or a real one was lost")
        XCTAssertTrue(rig.registry.all().isEmpty)
        XCTAssertEqual(rig.h.engine.cancelledIDs.count, 54, "the probe cancels exactly its own alarms")
        XCTAssertFalse(rig.h.engine.cancelledIDs.contains { realIDs.contains($0) })
        XCTAssertEqual(rig.h.store.load(), storeBefore)
        XCTAssertFalse(rig.lab.isProbing)
    }

    func testProbeLimitStopsAtMaxProbeWhenNothingRefuses() async throws {
        let rig = try makeRig()
        let accepted = await rig.lab.probeLimit(maxProbe: 5)

        XCTAssertEqual(accepted, 5)
        XCTAssertTrue(rig.lab.log.contains { $0.contains("No limit reached after 5 probe alarms") }, "\(rig.lab.log)")
        XCTAssertTrue(rig.h.engine.scheduled.isEmpty)
        XCTAssertTrue(rig.registry.all().isEmpty)
    }

    // MARK: Registry

    func testARegistryOnTheSameDefaultsReadsTheSameIDsAfterRelaunch() throws {
        let defaults = UserDefaults(suiteName: "birdi.lab.tests.\(UUID().uuidString)")!
        let first = LabRegistry(defaults: defaults)
        let a = LabEntry(id: UUID(), variant: "A", scheduledFor: Date(timeIntervalSince1970: 1_800_000_000.25))
        let b = LabEntry(id: UUID(), variant: "B", scheduledFor: Date(timeIntervalSince1970: 1_800_000_060))
        first.add(a)
        first.add(b)

        let second = LabRegistry(defaults: defaults)
        XCTAssertEqual(second.ids, [a.id, b.id])
        XCTAssertEqual(second.all(), [a, b])

        second.remove(a.id)
        XCTAssertEqual(LabRegistry(defaults: defaults).ids, [b.id])
        second.clear()
        XCTAssertTrue(LabRegistry(defaults: defaults).all().isEmpty)
    }

    func testTheRegistryUsesItsOwnKeyAndCorruptDataReadsAsEmpty() throws {
        XCTAssertEqual(LabRegistry.defaultKey, "birdi.lab.alarmIDs.v1")
        let defaults = UserDefaults(suiteName: "birdi.lab.tests.\(UUID().uuidString)")!
        defaults.set(Data("not json".utf8), forKey: "birdi.lab.alarmIDs.v1")
        let registry = LabRegistry(defaults: defaults)
        XCTAssertTrue(registry.all().isEmpty)
        XCTAssertTrue(registry.ids.isEmpty)

        // Adding after corruption starts a clean list, and it never touches the occurrence store's key.
        registry.add(LabEntry(id: UUID(), variant: "A", scheduledFor: Date()))
        XCTAssertEqual(registry.all().count, 1)
        XCTAssertNil(defaults.data(forKey: ScheduledOccurrenceStore.defaultKey))
    }

    func testAddingAnEntryWithTheSameIDReplacesIt() {
        let defaults = UserDefaults(suiteName: "birdi.lab.tests.\(UUID().uuidString)")!
        let registry = LabRegistry(defaults: defaults)
        let id = UUID()
        registry.add(LabEntry(id: id, variant: "old", scheduledFor: Date(timeIntervalSince1970: 1)))
        registry.add(LabEntry(id: id, variant: "new", scheduledFor: Date(timeIntervalSince1970: 2)))
        XCTAssertEqual(registry.all().map(\.variant), ["new"])
    }

    // MARK: Variants, burst, observation, permission

    func testVariantsCoverSpikeFilesTheShippingToneBothSpellingsLibrarySoundsAndTheSystemDefault() throws {
        let rig = try makeRig()
        let byID = Dictionary(rig.lab.variants.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        XCTAssertEqual(byID["spike_le_20s"]?.toneFileName, "spike_le_20s.caf")
        XCTAssertEqual(byID["spike_be_45s"]?.toneFileName, "spike_be_45s.caf")
        XCTAssertEqual(byID["crisp_chime"]?.toneFileName, "crisp_chime.caf")
        XCTAssertEqual(byID["crisp_chime_no_extension"]?.toneFileName, "crisp_chime")
        XCTAssertEqual(byID["lab_libsounds"]?.toneFileName, "lab_libsounds.caf")
        XCTAssertEqual(byID["lab_aac"]?.toneFileName, "lab_aac.m4a")
        XCTAssertTrue(byID.keys.contains("system_default"))
        XCTAssertNil(byID["system_default"]?.toneFileName)
        XCTAssertNil(byID["soft_bell"], "only the shipping crisp_chime and spike entries are variants")
        XCTAssertEqual(Set(rig.lab.variants.map(\.id)).count, rig.lab.variants.count)
    }

    func testBurstSchedulesFiveChimeAlarmsTwoMinutesApart() async throws {
        let rig = try makeRig()
        await rig.lab.scheduleBurst()

        let fireDates = rig.h.requestsByFireDate.map(\.fireDate)
        XCTAssertEqual(fireDates.count, 5)
        for (index, date) in fireDates.enumerated() {
            XCTAssertEqual(date, rig.h.clock.now.addingTimeInterval(Double((index + 1) * 120)))
        }
        XCTAssertTrue(rig.h.requestsByFireDate.allSatisfy { $0.toneFileName == "crisp_chime.caf" })
        XCTAssertEqual(rig.registry.all().count, 5)
    }

    func testPollLiveLogsTheFirstAlertingTimeOnceWithLatenessInSeconds() async throws {
        let rig = try makeRig()
        await rig.lab.scheduleTest(try variant(rig, id: "crisp_chime"))
        let entry = try XCTUnwrap(rig.registry.all().first)

        // Scheduled, not yet ringing: nothing to log.
        let before = rig.lab.log.count
        await rig.lab.pollLive()
        XCTAssertEqual(rig.lab.log.count, before)

        rig.h.engine.setState(.alerting, for: entry.id)
        rig.h.clock.now = entry.scheduledFor.addingTimeInterval(2.2)
        await rig.lab.pollLive()

        let observed = rig.lab.log.dropFirst(before)
        XCTAssertEqual(observed.count, 1)
        let line = try XCTUnwrap(observed.first)
        XCTAssertTrue(line.contains("alerting first seen at \(AlarmKitLab.clockString(rig.h.clock.now))"), line)
        XCTAssertTrue(line.contains("scheduled for \(AlarmKitLab.clockString(entry.scheduledFor))"), line)
        XCTAssertTrue(line.contains("late by 2 s"), line)

        // Seeing it again does not log again.
        rig.h.clock.now = entry.scheduledFor.addingTimeInterval(5)
        await rig.lab.pollLive()
        XCTAssertEqual(rig.lab.log.dropFirst(before).count, 1)
    }

    func testAnAlertingAlarmThatIsNotALabAlarmIsNotLogged() async throws {
        let rig = try makeRig()
        try rig.h.insertAlarm()
        await rig.h.scheduler.resyncAll(reason: .launch)
        let realID = try XCTUnwrap(rig.h.engine.scheduled.keys.first)
        rig.h.engine.setState(.alerting, for: realID)

        await rig.lab.pollLive()

        XCTAssertTrue(rig.lab.log.isEmpty)
    }

    func testPermissionIsRequestedOnceAndADeniedAnswerSchedulesNothing() async throws {
        let rig = try makeRig(authorization: .notDetermined)
        rig.h.engine.authorizationOnRequest = .denied

        await rig.lab.scheduleTest(try variant(rig, id: "crisp_chime"))
        await rig.lab.scheduleBurst()

        XCTAssertEqual(rig.h.engine.requestCount, 1)
        XCTAssertTrue(rig.h.engine.scheduled.isEmpty)
        XCTAssertTrue(rig.registry.all().isEmpty)
        XCTAssertTrue(rig.lab.log.contains { $0.contains("permission is denied") }, "\(rig.lab.log)")
    }

    func testAScheduleFailureLeavesNoRegistryEntryBehind() async throws {
        let rig = try makeRig()
        rig.h.engine.scheduleFailure = .other("boom")

        await rig.lab.scheduleTest(try variant(rig, id: "crisp_chime"))

        XCTAssertTrue(rig.registry.all().isEmpty)
        XCTAssertTrue(rig.lab.log.last?.contains("FAILED to schedule") == true, "\(rig.lab.log)")
    }

    // MARK: Report

    func testReportTextHasTheIOSVersionAndEveryLogLine() async throws {
        let rig = try makeRig()
        await rig.lab.scheduleTest(try variant(rig, id: "crisp_chime"))
        await rig.lab.scheduleBurst(count: 2, spacingMinutes: 1)
        await rig.lab.cancelAllLabAlarms()
        XCTAssertGreaterThanOrEqual(rig.lab.log.count, 4)

        let report = rig.lab.reportText()

        XCTAssertTrue(report.contains("iOS version: \(UIDevice.current.systemVersion)"), report)
        XCTAssertTrue(report.contains("Device model:"), report)
        for line in rig.lab.log {
            XCTAssertTrue(report.contains(line), "missing log line: \(line)")
        }
    }

    // MARK: Library/Sounds

    func testPrepareLibrarySoundsEncodesAnAACCopyOfTheChimeAndCopiesTheLittleEndianFileWhenBundled() throws {
        let rig = try makeRig()

        try rig.lab.prepareLibrarySounds()

        let sounds = rig.libraryDirectory.appendingPathComponent("Sounds", isDirectory: true)
        let aac = sounds.appendingPathComponent(AlarmKitLab.libraryAACName)
        XCTAssertTrue(FileManager.default.fileExists(atPath: aac.path), "\(rig.lab.log)")
        let encoded = try AVAudioFile(forReading: aac)
        let seconds = Double(encoded.length) / encoded.processingFormat.sampleRate
        XCTAssertEqual(seconds, 20, accuracy: 0.5)

        // The little-endian spike file ships in the bundle, so its Library/Sounds copy must exist.
        XCTAssertNotNil(Bundle.main.url(forResource: "spike_le_20s", withExtension: "caf"))
        let copy = sounds.appendingPathComponent(AlarmKitLab.libraryCAFName)
        XCTAssertTrue(FileManager.default.fileExists(atPath: copy.path), "\(rig.lab.log)")
        let original = try XCTUnwrap(Bundle.main.url(forResource: "spike_le_20s", withExtension: "caf"))
        XCTAssertEqual(try Data(contentsOf: copy), try Data(contentsOf: original))

        // Running it again replaces the files without failing.
        try rig.lab.prepareLibrarySounds()
        XCTAssertTrue(FileManager.default.fileExists(atPath: aac.path))
    }

    // MARK: Bundled spike files (FND-07)

    func testTheFourSpikeFilesAreListedInTheManifestAndShipInTheAppBundle() throws {
        let manifestURL = try XCTUnwrap(Bundle.main.url(forResource: "sounds", withExtension: "json"))
        let catalog = try SoundCatalog.decode(Data(contentsOf: manifestURL))

        let spikes = catalog.sounds.filter { $0.kind == .spike }
        XCTAssertEqual(
            Set(spikes.map(\.file)),
            ["spike_be_20s.caf", "spike_le_20s.caf", "spike_be_45s.caf", "spike_pcm_20s.wav"]
        )
        for spike in spikes {
            let name = (spike.file as NSString).deletingPathExtension
            let ext = (spike.file as NSString).pathExtension
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: ext), "\(spike.file) is missing from the bundle")
            XCTAssertEqual(spike.license, "CC0-1.0")
            // A spike file resolves as an alarm tone, because the lab plays it by name.
            XCTAssertEqual(catalog.alarmToneFileName(for: spike.id), spike.file)
        }
        // They are not tones, so they never show up in the tone picker.
        XCTAssertEqual(catalog.tones.count, 2)
    }

    // MARK: Phase 3 chain and cancel probes (D-15, HS-09)

    func testChainBurstSchedulesSixChimeAlarmsOneMinuteApart() async throws {
        let rig = try makeRig()
        await rig.lab.scheduleBurst(count: 6, spacingMinutes: 1)

        let fireDates = rig.h.requestsByFireDate.map(\.fireDate)
        XCTAssertEqual(fireDates.count, 6)
        XCTAssertEqual(rig.registry.all().count, 6)
        for (index, date) in fireDates.enumerated() {
            XCTAssertEqual(date, rig.h.clock.now.addingTimeInterval(Double((index + 1) * 60)))
        }
        XCTAssertTrue(rig.h.requestsByFireDate.allSatisfy { $0.toneFileName == "crisp_chime.caf" })
    }

    func testStoppingOlderAlertsLeavesRealAlarmsRinging() async throws {
        let rig = try makeRig()
        try rig.h.insertAlarm()
        await rig.h.scheduler.resyncAll(reason: .launch)
        let realID = try XCTUnwrap(rig.h.engine.scheduled.keys.first)

        await rig.lab.scheduleBurst(count: 3, spacingMinutes: 1)
        let orderedLab = rig.registry.all().sorted { $0.scheduledFor < $1.scheduledFor }
        XCTAssertEqual(orderedLab.count, 3)

        for entry in orderedLab {
            rig.h.engine.setState(.alerting, for: entry.id)
        }
        rig.h.engine.setState(.alerting, for: realID)

        // When the toggle is off, pollLive stops nothing.
        XCTAssertFalse(rig.lab.stopsOlderAlerts)
        await rig.lab.pollLive()
        XCTAssertTrue(rig.h.engine.stoppedIDs.isEmpty)

        rig.lab.stopsOlderAlerts = true
        await rig.lab.pollLive()

        XCTAssertEqual(Set(rig.h.engine.stoppedIDs), [orderedLab[0].id, orderedLab[1].id])
        XCTAssertFalse(rig.h.engine.stoppedIDs.contains(orderedLab[2].id))
        XCTAssertFalse(rig.h.engine.stoppedIDs.contains(realID))
        XCTAssertNotNil(rig.h.engine.scheduled[orderedLab[2].id])
        XCTAssertNotNil(rig.h.engine.scheduled[realID])
    }

    func testCancelProbeCancelsOnlyItsOwnAlarms() async throws {
        let sleeper = ProbeSleeper()
        let rig = try makeRig(sleep: { seconds in
            await MainActor.run {
                sleeper.calls.append(seconds)
                sleeper.onSleep?(seconds)
            }
        })
        let clock = rig.h.clock
        let start = clock.now
        sleeper.onSleep = { seconds in
            clock.now = clock.now.addingTimeInterval(seconds)
        }

        // A real alarm and an unrelated lab alarm must both stay untouched.
        try rig.h.insertAlarm()
        await rig.h.scheduler.resyncAll(reason: .launch)
        let realIDs = Set(rig.h.engine.scheduled.keys)
        await rig.lab.scheduleTest(try variant(rig, id: "crisp_chime"))
        let otherLabID = try XCTUnwrap(rig.registry.all().first?.id)

        await rig.lab.scheduleCancelProbe()

        let cancelled = rig.h.engine.cancelledIDs
        XCTAssertEqual(cancelled.count, 3)
        XCTAssertFalse(cancelled.contains(otherLabID))
        XCTAssertFalse(cancelled.contains { realIDs.contains($0) })
        XCTAssertNotNil(rig.h.engine.scheduled[otherLabID])
        for id in realIDs {
            XCTAssertNotNil(rig.h.engine.scheduled[id])
        }

        // Sleeps land at +50, +115, +178, then 30 s after the +180 s alarm (+210).
        XCTAssertEqual(sleeper.calls, [50, 65, 63, 32])
        XCTAssertEqual(clock.now, start.addingTimeInterval(210))

        // Log contains one line per cancel with each lead.
        for lead in [10, 5, 2] {
            XCTAssertTrue(
                rig.lab.log.contains { $0.contains("cancelled \(lead) s before") },
                "missing cancel log for \(lead) s lead: \(rig.lab.log)"
            )
        }

        // The probe removed its own entries from the registry after the tail wait,
        // leaving the unrelated lab alarm in place.
        XCTAssertEqual(rig.registry.ids, [otherLabID])

        // If a cancelled probe alarm alerts anyway later in the same visit, pollLive logs it.
        let probeID = cancelled[0]
        rig.h.engine.insertUntracked(id: probeID, fireDate: start.addingTimeInterval(60))
        rig.h.engine.setState(.alerting, for: probeID)
        await rig.lab.pollLive()
        XCTAssertTrue(
            rig.lab.log.contains { $0.contains("rang although it was cancelled") },
            "expected cancelled-ring warning: \(rig.lab.log)"
        )
    }

    func testALateCancelIsNotMeasured() async throws {
        let sleeper = ProbeSleeper()
        let rig = try makeRig(sleep: { seconds in
            await MainActor.run {
                sleeper.calls.append(seconds)
                sleeper.onSleep?(seconds)
            }
        })
        let clock = rig.h.clock
        sleeper.onSleep = { seconds in
            // First wait wakes up 2 seconds late (simulating suspension).
            let extra: TimeInterval = sleeper.calls.count == 1 ? 2 : 0
            clock.now = clock.now.addingTimeInterval(seconds + extra)
        }

        await rig.lab.scheduleCancelProbe()

        XCTAssertTrue(
            rig.lab.log.contains { $0.contains("10 s lead") && $0.contains("not measured: Birdi was not running") },
            "expected late cancel log: \(rig.lab.log)"
        )
        XCTAssertFalse(
            rig.lab.log.contains { $0.contains("cancelled 10 s before") },
            "late cancel must not record a measured lead: \(rig.lab.log)"
        )
        XCTAssertTrue(
            rig.lab.log.contains { $0.contains("cancelled 5 s before") },
            "on-time cancel should still be recorded: \(rig.lab.log)"
        )
        XCTAssertTrue(
            rig.lab.log.contains { $0.contains("cancelled 2 s before") },
            "on-time cancel should still be recorded: \(rig.lab.log)"
        )

        // A late-cancelled probe alarm carries no measured result even if seen alerting later.
        let lateProbeID = rig.h.engine.cancelledIDs[0]
        rig.h.engine.insertUntracked(id: lateProbeID, fireDate: clock.now)
        rig.h.engine.setState(.alerting, for: lateProbeID)
        await rig.lab.pollLive()
        XCTAssertFalse(
            rig.lab.log.contains { $0.contains("10 s lead") && $0.contains("rang although it was cancelled") },
            "late cancel must not log a lead result: \(rig.lab.log)"
        )
    }

    func testTheScreenStaysAwakeOnlyWhileAProbeNeedsIt() async throws {
        let sleeper = ProbeSleeper()
        let rig = try makeRig(sleep: { seconds in
            await MainActor.run {
                sleeper.calls.append(seconds)
                sleeper.onSleep?(seconds)
            }
        })
        let clock = rig.h.clock
        let lab = rig.lab
        let registry = rig.registry
        sleeper.onSleep = { seconds in
            sleeper.awakeSamples.append(lab.needsScreenAwake)
            sleeper.registryCounts.append(registry.all().count)
            clock.now = clock.now.addingTimeInterval(seconds)
        }

        XCTAssertFalse(lab.needsScreenAwake)

        lab.stopsOlderAlerts = true
        XCTAssertTrue(lab.needsScreenAwake)

        lab.stopsOlderAlerts = false
        XCTAssertFalse(lab.needsScreenAwake)

        await lab.scheduleCancelProbe()

        // Screen stayed awake through all 3 cancel waits and the 30 s tail wait after the last alarm.
        XCTAssertEqual(sleeper.awakeSamples, [true, true, true, true])
        // The last probe entry stayed in the registry during the final 30 s wait.
        XCTAssertEqual(sleeper.registryCounts.last, 1)
        XCTAssertFalse(lab.needsScreenAwake)
        XCTAssertTrue(registry.all().isEmpty)
    }
}

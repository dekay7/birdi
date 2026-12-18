import Foundation
import SwiftData
import Testing

@testable import BirdiShared

@Suite("SwiftData models", .serialized)
@MainActor
struct ModelTests {
    private func makeContainer() throws -> ModelContainer {
        try BirdiModelContainer.make(inMemory: true)
    }

    private func epoch(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }

    // MARK: Tracer

    @Test("tracer: an alarm saved through the container reads back as the same draft")
    func tracerAlarmRoundTrip() throws {
        let container = try makeContainer()
        let writer = ModelContext(container)
        let alarm = WakeAlarm(draft: .newAlarm())
        writer.insert(alarm)
        try writer.save()

        let reader = ModelContext(container)
        let stored = try reader.fetch(FetchDescriptor<WakeAlarm>())
        #expect(stored.count == 1)
        #expect(stored.first?.draft == AlarmDraft.newAlarm().validated())
        #expect(stored.first?.id == alarm.id)
    }

    @Test("the container declares schema version 1.0.0 and a migration plan listing it")
    func schemaVersion() {
        #expect(BirdiSchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(BirdiMigrationPlan.schemas.count == 1)
        #expect(BirdiMigrationPlan.stages.isEmpty)
    }

    // MARK: DATA-01

    @Test("DATA-01 adjacency: identical alarms with different ids stay two rows")
    func identicalAlarmsStayTwoRows() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        context.insert(WakeAlarm(draft: .newAlarm()))
        context.insert(WakeAlarm(draft: .newAlarm()))
        try context.save()

        let stored = try ModelContext(container).fetch(FetchDescriptor<WakeAlarm>())
        #expect(stored.count == 2)
        #expect(Set(stored.map(\.id)).count == 2)
    }

    @Test("DATA-01 empty: WakeAlarm() saves and reads back with every blueprint default")
    func defaultAlarmReadsBackWithDefaults() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        context.insert(WakeAlarm())
        try context.save()

        let stored = try #require(try ModelContext(container).fetch(FetchDescriptor<WakeAlarm>()).first)
        #expect(stored.label == "")
        #expect(stored.hour == 7)
        #expect(stored.minute == 0)
        #expect(stored.repeatDays == [])
        #expect(stored.isEnabled == true)
        #expect(stored.skippedOccurrence == nil)
        #expect(stored.sunrise == SunriseConfig())
        #expect(stored.audio == AudioConfig())
        #expect(stored.heavySleeper == HeavySleeperConfig())
        #expect(stored.wakeUpCheckEnabled == false)
        #expect(stored.wakeUpCheckDelayMinutes == 5)
    }

    @Test("a non-default alarm keeps every field through a save and fetch")
    func nonDefaultAlarmRoundTrip() throws {
        var draft = AlarmDraft(
            label: "Gym",
            hour: 5,
            minute: 45,
            repeatDays: [1, 7],
            isEnabled: false,
            wakeUpCheckEnabled: true,
            wakeUpCheckDelayMinutes: 10
        )
        draft.sunrise = SunriseConfig(isEnabled: false, durationMinutes: 30, useScreenSunrise: false)
        draft.audio = AudioConfig(preAlarmSoundID: nil, primaryAlarmSoundID: "crisp_chime", preAlarmMaxVolume: 0.65)
        draft.heavySleeper = HeavySleeperConfig(isEnabled: true, challengeType: .mantra, targetCount: 3)

        let container = try makeContainer()
        let context = ModelContext(container)
        let alarm = WakeAlarm(draft: draft)
        alarm.skippedOccurrence = epoch(1_800_000_000)
        context.insert(alarm)
        try context.save()

        let stored = try #require(try ModelContext(container).fetch(FetchDescriptor<WakeAlarm>()).first)
        #expect(stored.draft == draft.validated())
        #expect(stored.skippedOccurrence == epoch(1_800_000_000))
        // A nil pre-alarm sound survives the JSON blob, it does not revert to the default.
        #expect(stored.audio.preAlarmSoundID == nil)
    }

    // MARK: Config storage (json-blob)

    @Test("T-01-11: a garbage sunrise blob reads as the default SunriseConfig")
    func garbageBlobReadsAsDefault() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let alarm = WakeAlarm()
        alarm.sunriseData = Data("garbage".utf8)
        alarm.audioData = Data("{\"primaryAlarmSoundID\":".utf8)
        alarm.heavySleeperData = Data([0xFF, 0x00, 0xFE])
        context.insert(alarm)
        try context.save()

        let stored = try #require(try ModelContext(container).fetch(FetchDescriptor<WakeAlarm>()).first)
        #expect(stored.sunrise == SunriseConfig())
        #expect(stored.audio == AudioConfig())
        #expect(stored.heavySleeper == HeavySleeperConfig())
        // The alarm stays schedulable.
        #expect(stored.spec.sunriseEnabled == true)
    }

    @Test("an empty blob reads as the default config")
    func emptyBlobReadsAsDefault() {
        let alarm = WakeAlarm()
        alarm.sunriseData = Data()
        #expect(alarm.sunrise == SunriseConfig())
    }

    @Test("a blob missing fields reads with the property defaults, so a future added field is safe")
    func partialBlobUsesTolerantDecoder() {
        let alarm = WakeAlarm()
        alarm.sunriseData = Data(#"{"durationMinutes":10,"someFutureField":true}"#.utf8)
        #expect(alarm.sunrise.durationMinutes == 10)
        #expect(alarm.sunrise.isEnabled == true)
        #expect(alarm.sunrise.useScreenSunrise == true)
        #expect(alarm.sunrise.requireAtHome == true)
    }

    @Test("a stored `{}` blob reads as the default config")
    func emptyObjectBlobReadsAsDefault() {
        let alarm = WakeAlarm()
        alarm.heavySleeperData = Data("{}".utf8)
        #expect(alarm.heavySleeper == HeavySleeperConfig())
    }

    @Test("equal configs encode to equal bytes (sorted keys)")
    func encodingIsDeterministic() {
        let first = WakeAlarm()
        let second = WakeAlarm()
        let config = SunriseConfig(isEnabled: true, durationMinutes: 15)
        first.sunrise = config
        second.sunrise = config
        #expect(first.sunriseData == second.sunriseData)
        #expect(!first.sunriseData.isEmpty)
    }

    // MARK: Mapping

    @Test("apply validates the draft before writing it")
    func applyValidates() {
        let alarm = WakeAlarm()
        alarm.apply(AlarmDraft(hour: 99, minute: -4, repeatDays: [9, 3, 3, 0]))
        #expect(alarm.hour == 23)
        #expect(alarm.minute == 0)
        #expect(alarm.repeatDays == [3])
    }

    @Test("apply leaves skippedOccurrence untouched")
    func applyKeepsSkippedOccurrence() {
        let alarm = WakeAlarm()
        alarm.skippedOccurrence = epoch(1_800_000_000)
        alarm.apply(AlarmDraft(hour: 6))
        #expect(alarm.skippedOccurrence == epoch(1_800_000_000))
    }

    @Test("spec carries the id, skipped occurrence and every scheduling field")
    func specMapping() {
        var draft = AlarmDraft(hour: 6, minute: 30, repeatDays: [2, 4], wakeUpCheckEnabled: true, wakeUpCheckDelayMinutes: 10)
        draft.sunrise = SunriseConfig(isEnabled: true, durationMinutes: 15)
        draft.audio = AudioConfig(primaryAlarmSoundID: "crisp_chime")
        let alarm = WakeAlarm(draft: draft)
        alarm.skippedOccurrence = epoch(1_800_000_000)

        let spec = alarm.spec
        #expect(spec == draft.validated().spec(id: alarm.id, skippedOccurrence: epoch(1_800_000_000)))
        #expect(spec.id == alarm.id)
        #expect(spec.skippedOccurrence == epoch(1_800_000_000))
        #expect(spec.sunriseDurationMinutes == 15)
        #expect(spec.wakeUpCheckDelayMinutes == 10)
    }

    // MARK: DATA-02

    @Test("DATA-02 adjacency: two records with the same alarm and time stay two rows, and matching finds both")
    func recordsAreNotMerged() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let alarmID = UUID()
        let time = epoch(1_800_000_000)
        context.insert(WakeRecord(alarmID: alarmID, scheduledTime: time))
        context.insert(WakeRecord(alarmID: alarmID, scheduledTime: time))
        context.insert(WakeRecord(alarmID: alarmID, scheduledTime: epoch(1_800_086_400)))
        context.insert(WakeRecord(alarmID: UUID(), scheduledTime: time))
        try context.save()

        let reader = ModelContext(container)
        #expect(try reader.fetch(FetchDescriptor<WakeRecord>()).count == 4)
        let matches = try reader.fetch(WakeRecord.matching(alarmID: alarmID, scheduledTime: time))
        #expect(matches.count == 2)
        #expect(matches.allSatisfy { $0.alarmID == alarmID && $0.scheduledTime == time })
    }

    @Test("matching returns nothing when no record exists, so the caller inserts")
    func matchingEmpty() throws {
        let container = try makeContainer()
        let reader = ModelContext(container)
        let matches = try reader.fetch(WakeRecord.matching(alarmID: UUID(), scheduledTime: epoch(5)))
        #expect(matches.isEmpty)
    }

    @Test("DATA-02 empty: nil wakeUpCheckPassed and nil challengeCompleted read back as nil, false stays false")
    func triStateStaysDistinct() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let untouched = WakeRecord(alarmID: UUID(), scheduledTime: epoch(100))
        let failed = WakeRecord(alarmID: UUID(), scheduledTime: epoch(200), challengeCompleted: .tap)
        failed.wakeUpCheckPassed = false
        context.insert(untouched)
        context.insert(failed)
        try context.save()

        let reader = ModelContext(container)
        let stored = try reader.fetch(FetchDescriptor<WakeRecord>())
        let readUntouched = try #require(stored.first { $0.id == untouched.id })
        let readFailed = try #require(stored.first { $0.id == failed.id })
        #expect(readUntouched.wakeUpCheckPassed == nil)
        #expect(readUntouched.challengeCompleted == nil)
        #expect(readFailed.wakeUpCheckPassed == false)
        #expect(readFailed.challengeCompleted == .tap)
    }

    @Test("a stored challenge value this build does not know reads as shake")
    func unknownChallengeRawReadsAsShake() {
        let record = WakeRecord(alarmID: UUID(), scheduledTime: epoch(1))
        record.challengeCompletedRaw = "somethingFromTheFuture"
        #expect(record.challengeCompleted == .shake)
    }

    @Test("a WakeRecord's defaults use fixed epoch dates")
    func recordDefaults() {
        let record = WakeRecord(alarmID: UUID(), scheduledTime: epoch(1))
        #expect(record.dismissedEarly == false)
        #expect(record.backupChainExhausted == false)
        #expect(record.briefingShown == false)
        #expect(record.wakeUpCheckPassed == nil)
        #expect(record.challengeCompletedRaw == nil)
    }

    @Test("DATA-02 ordering: sortedHistory is newest first, then id ascending for equal times")
    func sortedHistoryOrder() {
        let low = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let high = UUID(uuidString: "FFFFFFFF-0000-0000-0000-000000000001")!
        let newest = WakeRecord(alarmID: UUID(), scheduledTime: epoch(3_000))
        let tieHigh = WakeRecord(alarmID: UUID(), scheduledTime: epoch(2_000))
        let tieLow = WakeRecord(alarmID: UUID(), scheduledTime: epoch(2_000))
        let oldest = WakeRecord(alarmID: UUID(), scheduledTime: epoch(1_000))
        tieHigh.id = high
        tieLow.id = low

        let forward = WakeRecord.sortedHistory([oldest, tieHigh, newest, tieLow])
        let backward = WakeRecord.sortedHistory([tieLow, newest, tieHigh, oldest])
        #expect(forward.map(\.id) == [newest.id, low, high, oldest.id])
        #expect(backward.map(\.id) == forward.map(\.id))
    }

    @Test("occurrenceRef pairs the alarm id with the scheduled time")
    func occurrenceRef() {
        let alarmID = UUID()
        let record = WakeRecord(alarmID: alarmID, scheduledTime: epoch(42))
        #expect(record.occurrenceRef == OccurrenceRef(alarmID: alarmID, originalFireDate: epoch(42)))
    }
}

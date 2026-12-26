import Foundation
import Testing
@testable import BirdiCore

@Suite("AlarmDraft (EDIT-01, EDIT-02)")
struct AlarmDraftTests {
    // MARK: Tracer

    /// Tracer: the new-alarm draft flows through validation and the spec mapping into the scheduling engine.
    @Test func newAlarmFlowsIntoDesiredOccurrences() {
        let ny = makeCalendar("America/New_York")
        let now = makeDate(ny, 2026, 6, 1, 12)  // Monday noon
        let spec = AlarmDraft.newAlarm().validated().spec(id: UUID(), skippedOccurrence: nil)
        let occurrences = desiredOccurrences(
            specs: [spec], now: now, calendar: ny, policy: .standard, handled: .none, includeWakeUpChecks: true
        )
        let primaries = occurrences.filter { $0.kind == .primary }
        #expect(primaries.count == 10)
        #expect(occurrences.count == 10)
        for occurrence in primaries {
            let p = parts(occurrence.fireDate, ny)
            #expect(p.hour == 7 && p.minute == 0)
            #expect((2...6).contains(p.weekday))
        }
    }

    // MARK: D-05 defaults

    @Test func newAlarmMatchesD05Defaults() {
        let draft = AlarmDraft.newAlarm()
        #expect(draft.label == "")
        #expect(draft.hour == 7)
        #expect(draft.minute == 0)
        #expect(draft.repeatDays == [2, 3, 4, 5, 6])
        #expect(draft.isEnabled == true)
        #expect(draft.sunrise.isEnabled == true)
        #expect(draft.sunrise.durationMinutes == 20)
        #expect(draft.audio.primaryAlarmSoundID == "crisp_chime")
        #expect(draft.audio.preAlarmSoundID == "gentle_birds")
        #expect(draft.heavySleeper == HeavySleeperConfig())
        #expect(draft.wakeUpCheckEnabled == false)
        #expect(draft.wakeUpCheckDelayMinutes == 5)
    }

    @Test func newAlarmIsAlreadyValid() {
        let draft = AlarmDraft.newAlarm()
        #expect(draft.validated() == draft)
    }

    // MARK: validated()

    @Test func hourAndMinuteAreClamped() {
        var draft = AlarmDraft.newAlarm()
        draft.hour = 30
        draft.minute = -5
        let valid = draft.validated()
        #expect(valid.hour == 23)
        #expect(valid.minute == 0)

        draft.hour = -3
        draft.minute = 99
        let other = draft.validated()
        #expect(other.hour == 0)
        #expect(other.minute == 59)
    }

    @Test func repeatDaysAreFilteredDeduplicatedAndSorted() {
        var draft = AlarmDraft.newAlarm()
        draft.repeatDays = [7, 1, 1, 9, 0]
        #expect(draft.validated().repeatDays == [1, 7])
        draft.repeatDays = [5, 3, 3, 4, -1, 8]
        #expect(draft.validated().repeatDays == [3, 4, 5])
        draft.repeatDays = []
        #expect(draft.validated().repeatDays.isEmpty)
    }

    @Test func sunriseDurationSnapsToTheFourOptions() {
        var draft = AlarmDraft.newAlarm()
        for value in [10, 15, 20, 30] {
            draft.sunrise.durationMinutes = value
            #expect(draft.validated().sunrise.durationMinutes == value)
        }
        for value in [0, 25, 45, -10, 11] {
            draft.sunrise.durationMinutes = value
            #expect(draft.validated().sunrise.durationMinutes == 20)
        }
    }

    @Test func preAlarmVolumeIsClampedToZeroToOne() {
        var draft = AlarmDraft.newAlarm()
        draft.audio.preAlarmMaxVolume = 1.7
        #expect(draft.validated().audio.preAlarmMaxVolume == 1.0)
        draft.audio.preAlarmMaxVolume = -0.2
        #expect(draft.validated().audio.preAlarmMaxVolume == 0.0)
    }

    @Test func preAlarmVolumeSnapsToNearestFiveHundredths() {
        var draft = AlarmDraft.newAlarm()
        draft.audio.preAlarmMaxVolume = 0.43
        #expect(draft.validated().audio.preAlarmMaxVolume == 0.45)
        draft.audio.preAlarmMaxVolume = 0.42
        #expect(draft.validated().audio.preAlarmMaxVolume == 0.40)
        draft.audio.preAlarmMaxVolume = 0.4
        #expect(draft.validated().audio.preAlarmMaxVolume == 0.4)
    }

    @Test func wakeUpCheckDelayIsNormalized() {
        var draft = AlarmDraft.newAlarm()
        draft.wakeUpCheckDelayMinutes = 7
        #expect(draft.validated().wakeUpCheckDelayMinutes == 5)
        for value in [3, 5, 10, 15] {
            draft.wakeUpCheckDelayMinutes = value
            #expect(draft.validated().wakeUpCheckDelayMinutes == value)
        }
    }

    @Test func emptyPrimaryToneBecomesCrispChime() {
        var draft = AlarmDraft.newAlarm()
        draft.audio.primaryAlarmSoundID = ""
        #expect(draft.validated().audio.primaryAlarmSoundID == "crisp_chime")
        draft.audio.primaryAlarmSoundID = "soft_bell"
        #expect(draft.validated().audio.primaryAlarmSoundID == "soft_bell")
    }

    /// A loop can leave the library after an alarm was saved with it (three sounds were dropped in plan 02-06). Such an
    /// alarm opens with the default pre-alarm sound instead of a picker with nothing selected.
    @Test func aPreAlarmSoundThatIsNoLongerALoopBecomesTheDefault() {
        var draft = AlarmDraft.newAlarm()
        draft.audio.preAlarmSoundID = "retired_loop"
        #expect(draft.validated().audio.preAlarmSoundID == "gentle_birds")
        draft.audio.preAlarmSoundID = ""
        #expect(draft.validated().audio.preAlarmSoundID == "gentle_birds")
        for id in PreAlarmLoop.ids {
            draft.audio.preAlarmSoundID = id
            #expect(draft.validated().audio.preAlarmSoundID == id)
        }
    }

    @Test func noPreAlarmSoundStaysNone() {
        var draft = AlarmDraft.newAlarm()
        draft.audio.preAlarmSoundID = nil
        #expect(draft.validated().audio.preAlarmSoundID == nil)
    }

    @Test func d11AZeroOrNegativeHeavySleeperCountBecomesTwentyFive() {
        var draft = AlarmDraft.newAlarm()
        draft.heavySleeper.targetCount = 0
        #expect(draft.validated().heavySleeper.targetCount == 25)
        draft.heavySleeper.targetCount = -4
        #expect(draft.validated().heavySleeper.targetCount == 25)
    }

    @Test func d11ACountOfSeventyFiveBecomesFifty() {
        var draft = AlarmDraft.newAlarm()
        draft.heavySleeper.targetCount = 75
        #expect(draft.validated().heavySleeper.targetCount == 50)
    }

    @Test func validatedStoresANormalizedHeavySleeperConfig() {
        var draft = AlarmDraft.newAlarm()
        draft.heavySleeper.targetCount = 201
        draft.heavySleeper.mantraPhrase = "  wake up  "
        let valid = draft.validated()
        #expect(valid.heavySleeper.targetCount == 200)
        #expect(valid.heavySleeper.mantraPhrase == HeavySleeperConfig.defaultPhrase)
        #expect(valid.validated() == valid)
    }

    @Test func validatedIsIdempotent() {
        var draft = AlarmDraft.newAlarm()
        draft.label = "  \n Gym \t"
        draft.hour = 31
        draft.minute = 77
        draft.repeatDays = [7, 7, 2, 0, 12]
        draft.sunrise.durationMinutes = 25
        draft.audio.preAlarmMaxVolume = 0.43
        draft.audio.primaryAlarmSoundID = ""
        draft.wakeUpCheckDelayMinutes = 9
        draft.heavySleeper.targetCount = -1
        let once = draft.validated()
        #expect(once.validated() == once)
    }

    // MARK: Labels

    @Test func labelIsTrimmed() {
        var draft = AlarmDraft.newAlarm()
        draft.label = "  Gym  "
        #expect(draft.validated().label == "Gym")
        draft.label = "\n\tRun\n"
        #expect(draft.validated().label == "Run")
    }

    @Test func labelKeepsUnicodeUnchangedApartFromTrimming() {
        var draft = AlarmDraft.newAlarm()
        draft.label = "  Caf\u{E9} \u{1F426} \u{65E9}\u{8D77}\u{304D}  "
        #expect(draft.validated().label == "Caf\u{E9} \u{1F426} \u{65E9}\u{8D77}\u{304D}")
    }

    @Test func longEmojiLabelKeepsSixtyWholeCharacters() {
        var draft = AlarmDraft.newAlarm()
        draft.label = String(repeating: "\u{1F426}", count: 70)
        let valid = draft.validated()
        #expect(valid.label.count == AlarmDraft.maxLabelLength)
        #expect(valid.label == String(repeating: "\u{1F426}", count: 60))
    }

    @Test func accentedLettersAreNeverSplit() {
        var draft = AlarmDraft.newAlarm()
        // "e" plus a combining acute accent is one Character made of two scalars.
        draft.label = String(repeating: "e\u{301}", count: 80)
        let valid = draft.validated()
        #expect(valid.label.count == 60)
        #expect(valid.label.unicodeScalars.count == 120)
        // A family emoji joined with zero-width joiners is also one Character.
        draft.label = String(repeating: "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}", count: 65)
        #expect(draft.validated().label.count == 60)
    }

    @Test func emptyAndWhitespaceLabelsValidateToEmpty() {
        var draft = AlarmDraft.newAlarm()
        draft.label = ""
        #expect(draft.validated().label == "")
        draft.label = "   \n\t  "
        #expect(draft.validated().label == "")
    }

    @Test func displayLabelFallsBackToAlarm() {
        #expect(AlarmDraft.displayLabel("") == "Alarm")
        #expect(AlarmDraft.displayLabel("   ") == "Alarm")
        #expect(AlarmDraft.displayLabel("Gym") == "Gym")
    }

    // MARK: repeatSummary

    @Test func repeatSummaryNamesCommonPatterns() {
        #expect(AlarmDraft.repeatSummary([]) == "Once")
        #expect(AlarmDraft.repeatSummary([1, 2, 3, 4, 5, 6, 7]) == "Every day")
        #expect(AlarmDraft.repeatSummary([2, 3, 4, 5, 6]) == "Weekdays")
        #expect(AlarmDraft.repeatSummary([1, 7]) == "Weekends")
    }

    @Test func repeatSummaryListsOtherDaysInSundayFirstOrder() {
        #expect(AlarmDraft.repeatSummary([2, 4, 6]) == "Mon, Wed, Fri")
        #expect(AlarmDraft.repeatSummary([6, 4, 2]) == "Mon, Wed, Fri")
        #expect(AlarmDraft.repeatSummary([7, 1, 3]) == "Sun, Tue, Sat")
        #expect(AlarmDraft.repeatSummary([3]) == "Tue")
    }

    @Test func repeatSummaryIgnoresDuplicatesAndInvalidDays() {
        #expect(AlarmDraft.repeatSummary([2, 2, 3, 4, 5, 6, 9]) == "Weekdays")
        #expect(AlarmDraft.repeatSummary([0, 8]) == "Once")
    }

    // MARK: spec mapping

    @Test func specMapsEveryScheduledField() {
        let id = UUID()
        let skipped = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var draft = AlarmDraft.newAlarm()
        draft.hour = 6
        draft.minute = 45
        draft.repeatDays = [1, 7]
        draft.isEnabled = false
        draft.sunrise.isEnabled = false
        draft.sunrise.durationMinutes = 30
        draft.audio.primaryAlarmSoundID = "soft_bell"
        draft.wakeUpCheckEnabled = true
        draft.wakeUpCheckDelayMinutes = 10
        let spec = draft.spec(id: id, skippedOccurrence: skipped)
        #expect(spec.id == id)
        #expect(spec.hour == 6)
        #expect(spec.minute == 45)
        #expect(spec.repeatDays == [1, 7])
        #expect(spec.isEnabled == false)
        #expect(spec.skippedOccurrence == skipped)
        #expect(spec.sunriseEnabled == false)
        #expect(spec.sunriseDurationMinutes == 30)
        #expect(spec.wakeUpCheckEnabled == true)
        #expect(spec.wakeUpCheckDelayMinutes == 10)
        #expect(spec.toneID == "soft_bell")
    }

    // MARK: Coding

    @Test func draftRoundTripsAndEncodesDeterministically() throws {
        let draft = AlarmDraft.newAlarm()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(draft)
        let decoded = try JSONDecoder().decode(AlarmDraft.self, from: data)
        #expect(decoded == draft)
        #expect(try encoder.encode(decoded) == data)
    }
}

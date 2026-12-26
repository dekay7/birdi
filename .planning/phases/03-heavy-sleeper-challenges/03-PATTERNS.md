# Phase 3: Heavy Sleeper Challenges - Pattern Map

**Mapped:** 2026-12-26
**Files analyzed:** 74 (42 new, 32 modified)
**Analogs found:** 38 / 42 new files (4 have only a partial analog, see "No Analog Found"). Modified files are their own analog.

Line numbers are from branch `gsd/phase-01` at `4ada583`. All paths are git-tracked and relative to the repo root. The repo has no `HERMES.md` and no project skills. File names under "New" that are not in 03-RESEARCH.md are suggestions; the planner may merge them.

Short names: `Core/` = `Packages/BirdiCore/Sources/BirdiCore/`, `CoreTests/` = `Packages/BirdiCore/Tests/BirdiCoreTests/`. Code captions use full paths.

## Read First: Traps in Existing Code

These follow from the code as it is now. Most are not in 03-RESEARCH.md.

| # | Trap | Where | Consequence for plans |
|---|------|-------|-----------------------|
| 1 | The store decodes the whole array or nothing | `Birdi/Services/ScheduledOccurrenceStore.swift:24` | A new field on `ScheduledOccurrence` (the signature) must be Optional or have a tolerant decoder. A required field makes the old store read as empty, and the next pass cancels and rebuilds every alarm |
| 2 | `AlarmSpec` has no Heavy Sleeper field | `Core/AlarmSpec.swift:6-19`, filled in `Core/AlarmDraft.swift:90-104` | `desiredOccurrences` cannot see which alarms need a chain. Add a field with a default, and map it in `spec(id:skippedOccurrence:)` |
| 3 | A running pass keeps its own `entries` array and saves it repeatedly | `Birdi/Services/AlarmScheduler.swift:348-397` | A store edit made elsewhere during a pass is overwritten. Cancelled slots must live in the occurrence record (03-RESEARCH Pattern 2), not only in the store |
| 4 | An active chain is cancelled when ringing is turned off | `AlarmScheduler.swift:405-432` keeps only alerting alarms | D-05 needs the lock at the setter. The screen writes the setting directly in two places: `SettingsView.swift:10` and `:67`. `setRingAlarmsOnThisDevice` (`AlarmScheduler.swift:163`) is a third path, used only by tests |
| 5 | Confirming a Wake-Up Check cancels its alarm | `Birdi/Services/WakeUpCheckCoordinator.swift:194-196` | The check takes a chain slot (03-RESEARCH Pattern 3). With a challenge unfinished, "I'm up" would remove that ring. Refuse or refill the slot (03-UI-SPEC section 3). `sync` also cancels a check when its notification cannot be added (`:125-130`) |
| 6 | Checks are hard-coded without a challenge | `AlarmScheduler.swift:447-455`, `hasChallenge: false` | HS-12 needs the alarm's own flag. The test at `BirdiTests/AlarmSchedulerTests.swift:505` uses an alarm without Heavy Sleeper, so it stays valid |
| 7 | `BedsideSession` always re-enables auto-lock when it ends | `Birdi/Services/BedsideSession.swift:190` | A Bedside session ending under an open challenge turns auto-lock back on. The two owners must be coordinated |
| 8 | The Active Alarm shows the entry's own fire time | `Birdi/Services/BedsideCoordinator.swift:335` | For a backup this is T+n. The UI contract wants the alarm time, so use `originalFireDate` |
| 9 | The window's content identity is the AlarmKit ID | `Birdi/Views/Bedside/ActiveAlarmWindow.swift:27` | Each backup has a new ID, so an open challenge would lose its view state. Key the challenge on `OccurrenceRef` |
| 10 | A followed alarm absent at its fire time reports `.ended` | `Core/RingTracker.swift:54-59`, handled at `BedsideCoordinator.swift:304-321` | A backup that was cancelled but is still in the store looks like a ring that ended, and can restart the pre-alarm sound (`:312`) |
| 11 | `Reconcile` has the only exhaustive switch on `OccurrenceKind` | `Core/Reconcile.swift:109-114` | Adding `backup` breaks the build there and nowhere else. Every other use is an `==` test, so check each one by hand (list below) |
| 12 | Existing tests pin old behaviour | `CoreTests/ConfigsTests.swift:46` (object defaults), `CoreTests/AlarmDraftTests.swift:145-153` (0 becomes 1, 75 stays 75) | D-10 and D-11 change these on purpose. Update them in the same task |
| 13 | Validation runs only when a draft is saved | `Packages/BirdiShared/Sources/BirdiShared/Models/WakeAlarm+Mapping.swift:29-41` | Alarms already stored keep `toothbrush` and odd counts. Normalize also when the config is read for an occurrence record |
| 14 | The Lab log is held in memory, once per visit, and polling needs the screen open | `Birdi/Views/Settings/SettingsView.swift:75-85`, `AlarmKitLab.swift:227-240` | The log cannot show what happened while the phone was locked or Birdi was killed. For P1 and P4 the user's own observation is the evidence |

Uses of `.kind ==` to review for `backup`: `AlarmEventRecorder.swift:79,97`; `AlarmScheduler.swift:339,447`; `BedsideCoordinator.swift:371`; `BedsideSession.swift:342`; `WakeUpCheckCoordinator.swift:102,164`; `Core/Reconcile.swift:94`; `Core/WakeUpPrompt.swift:101`.

## File Classification

### New: BirdiCore (rules, Foundation only)

| New File | Role | Data Flow | Closest Analog | Match Quality |
|----------|------|-----------|----------------|---------------|
| `Core/BackupChain.swift` | utility | transform | `Core/WakeUpCheckTiming.swift`, `Core/Resync.swift` | exact |
| `Core/ChallengeSession.swift` | model | transform | `Core/WakeUpPrompt.swift` | exact |
| `Core/ShakeDetector.swift` | utility | streaming | `Core/RingTracker.swift` | exact |
| `Core/MantraMatcher.swift` | utility | transform | `Core/ActiveAlarm.swift` (pure enum rules) | role-match |
| `Core/PhotoRules.swift` | utility | transform | `Core/AlarmActions.swift` (time window rules) | role-match |
| `Core/PhotoObjectCatalog.swift` | model | transform | `Core/SoundCatalog.swift:116-126` (`PreAlarmLoop`) | exact |
| `Core/TapChallenge.swift` | utility | transform | `Core/ClockDrift.swift` | exact |
| `Core/ChallengeText.swift` | utility | transform | `Core/BedsideEntry.swift:82-126` | exact |

### New: BirdiCore tests (Swift Testing)

| New File | Role | Data Flow | Closest Analog | Match Quality |
|----------|------|-----------|----------------|---------------|
| `CoreTests/BackupChainTests.swift` | test | transform | `CoreTests/ResyncTests.swift` | exact |
| `CoreTests/ChallengeSessionTests.swift` | test | transform | `CoreTests/WakeUpPromptTests.swift` | exact |
| `CoreTests/ShakeDetectorTests.swift` | test | streaming | `CoreTests/RingTrackerTests.swift` | exact |
| `CoreTests/MantraMatcherTests.swift` | test | transform | `CoreTests/ActiveAlarmTests.swift` | role-match |
| `CoreTests/PhotoRulesTests.swift` | test | transform | `CoreTests/OccurrenceTests.swift` (fixed zones, DST) | role-match |
| `CoreTests/TapChallengeTests.swift` | test | transform | `CoreTests/ClockDriftTests.swift` | exact |
| `CoreTests/HeavySleeperConfigTests.swift` | test | transform | `CoreTests/ConfigsTests.swift` | exact |

### New: app

| New File | Role | Data Flow | Closest Analog | Match Quality |
|----------|------|-----------|----------------|---------------|
| `Birdi/Intents/OpenChallengeIntent.swift` | controller | request-response | `Birdi/App/AppDelegate.swift:119-134` | partial |
| `Birdi/Services/ChallengeCoordinator.swift` | service | event-driven | `Birdi/Services/WakeUpPromptCoordinator.swift` | exact |
| `Birdi/Services/ChallengeSessionStore.swift` | store | CRUD | `Birdi/Services/ScheduledOccurrenceStore.swift` | exact |
| `Birdi/Services/ChallengeNotifier.swift` | service | event-driven | `Birdi/Services/WakeUpCheckNotifier.swift` | exact |
| `Birdi/Services/Challenges/ChallengePermissions.swift` | service | request-response | `Birdi/Services/WakeUpCheckNotifier.swift:86-90` | role-match |
| `Birdi/Services/Challenges/ShakeSource.swift` | service | streaming | `Birdi/Services/BatteryMonitor.swift` | role-match |
| `Birdi/Services/Challenges/MantraListener.swift` | service | streaming | `Birdi/Services/AudioEngine.swift:16-47` (seam only) | partial |
| `Birdi/Services/Challenges/PhotoClassifier.swift` | service | request-response | `Birdi/Services/CallObserver.swift` (seam only) | partial |
| `Birdi/Services/Challenges/CameraSource.swift` | service | streaming | `Birdi/Services/AudioEngine.swift` (seam only) | partial |
| `Birdi/Views/Challenge/ChallengeView.swift` and shared frame | component | event-driven | `Birdi/Views/Bedside/ActiveAlarmView.swift` | exact |
| `Birdi/Views/Challenge/ShakeChallengeView.swift` | component | event-driven | `ActiveAlarmView.swift` | role-match |
| `Birdi/Views/Challenge/TapChallengeView.swift` | component | event-driven | `ActiveAlarmView.swift`; motion from `BedsideView.swift:117-136` | role-match |
| `Birdi/Views/Challenge/MantraChallengeView.swift` | component | event-driven | `ActiveAlarmView.swift` | role-match |
| `Birdi/Views/Challenge/PhotoHuntView.swift` (camera and picker) | component | event-driven | `ActiveAlarmView.swift` (layout only) | role-match |
| `Birdi/Views/Challenge/EscapeHatch.swift` | component | event-driven | `Birdi/Views/Bedside/SlideToWake.swift` | exact |
| `Birdi/Views/Challenge/ChallengeEndView.swift` | component | event-driven | `Birdi/Views/Home/WakeUpPromptView.swift:10-65` | role-match |
| `Birdi/Views/Editor/HeavySleeperSection.swift` | component | event-driven | `Birdi/Views/Editor/WakeUpCheckSection.swift` | exact |
| `Birdi/Views/Editor/PhotoObjectList.swift` | component | event-driven | `AlarmEditorView.swift:88-106` (multi-select) | role-match |
| `Birdi/Views/Home/ChallengeNoticesView.swift` | component | event-driven | `Birdi/Views/Home/BedsideNoticeView.swift` | exact |

### New: app tests (XCTest)

| New File | Role | Data Flow | Closest Analog | Match Quality |
|----------|------|-----------|----------------|---------------|
| `BirdiTests/ChallengeCoordinatorTests.swift` | test | event-driven | `BirdiTests/WakeUpPromptCoordinatorTests.swift` | exact |
| `BirdiTests/BackupChainSchedulerTests.swift` | test | CRUD | `BirdiTests/AlarmSchedulerTests.swift` | exact |
| `BirdiTests/ChallengePermissionTests.swift` | test | request-response | `BirdiTests/WakeUpCheckTests.swift:183-247` | exact |
| `BirdiTests/ChallengeSessionStoreTests.swift` | test | CRUD | `BirdiTests/ScheduledOccurrenceStoreTests.swift` | exact |
| `BirdiTests/PhotoClassifierTests.swift` | test | transform | `BirdiTests/AppBundleTests.swift:22-51` (manifest vs real bundle) | role-match |
| `BirdiTests/AlarmKitEngineTests.swift` | test | request-response | `BirdiTests/AlarmSchedulerTests.swift:132-147` | role-match |
| `BirdiTests/ChallengeLockTests.swift` | test | CRUD | `BirdiTests/AlarmLibraryTests.swift`, `SettingsFlowTests.swift` | exact |
| `BirdiTests/ChallengeWindowTests.swift` | test | event-driven | `BirdiTests/ActiveAlarmWindowTests.swift` | exact |

### Modified

| File | Role | Data Flow | What changes |
|------|------|-----------|--------------|
| `Core/Occurrence.swift` | model | transform | `case backup`; doc on `originalFireDate` |
| `Core/AlarmSpec.swift` | model | transform | Heavy Sleeper flag (trap 2) |
| `Core/AlarmDraft.swift` | model | transform | `validated()`: counts, phrase, objects; `spec(...)` mapping |
| `Core/Configs.swift` | model | transform | `countOptions`, new object defaults |
| `Core/Resync.swift` | utility | batch | Signature, chain occurrences, primaries first |
| `Core/Reconcile.swift` | utility | transform | `backup` case |
| `Core/ActiveAlarm.swift` | utility | transform | Ringing screen words, if not in `ChallengeText` |
| `Birdi/Services/AlarmScheduler.swift` | service | batch | Chain, signature, active chain kept, `makeRequest` |
| `Birdi/Services/AlarmEngine.swift` | service | request-response | `EngineAlarmRequest` and `FakeAlarmEngine` if the button needs more than `metadata.hasChallenge` |
| `Birdi/Services/AlarmKitEngine.swift` | service | request-response | Secondary button and intent |
| `Birdi/Services/AlarmEventRecorder.swift` | service | event-driven | Review only: it may insert the record before the challenge ends |
| `Birdi/Services/BedsideCoordinator.swift` | service | event-driven | Route not tied to the ring, `slideToWake` refusal, scene phases |
| `Birdi/Services/BedsideSession.swift` | service | event-driven | `imUp()` opens the challenge; auto-lock (trap 7) |
| `Birdi/Services/WakeUpCheckCoordinator.swift` | service | event-driven | `confirm` while a challenge is unfinished (trap 5) |
| `Birdi/Services/WakeUpPromptCoordinator.swift` | service | event-driven | Only through `setCoverBlocked` |
| `Birdi/Services/AlarmLibrary.swift`, `AlarmLibrary+Actions.swift` | service | CRUD | Lock on every mutation; `imUp` needs the challenge |
| `Birdi/App/AppServices.swift` | provider | event-driven | Build and wire the coordinator and seams |
| `Birdi/App/BirdiApp.swift` | config | event-driven | Launch order, scene phase |
| `Birdi/Views/Bedside/ActiveAlarmWindow.swift` | component | event-driven | Hosts the challenge; identity; no fade from the button |
| `Birdi/Views/Bedside/ActiveAlarmView.swift` | component | event-driven | Challenge lines, Start challenge |
| `Birdi/Views/Editor/AlarmEditorView.swift` | component | event-driven | New section after Audio (line 44), locked state |
| `Birdi/Views/Home/NextAlarmCard.swift`, `NextAlarmCardModel.swift` | component | transform | I'm Up hint and route, locked card |
| `Birdi/Views/Home/AlarmRowView.swift`, `AlarmsHomeView.swift` | component | event-driven | Locked row, notices, `deleteDisabled` |
| `Birdi/Views/Settings/SettingsView.swift` | component | event-driven | Ring toggle disabled while locked |
| `Birdi/Diagnostics/AlarmKitLab.swift`, `Birdi/Views/Diagnostics/AlarmKitLabView.swift` | service, component | batch | Chain probe |
| `project.yml` | config | none | Usage descriptions |
| `scripts/check_guards.sh` | config | batch | Guard 14 allow-list |
| `.github/workflows/ci-macos.yml` | config | batch | Info.plist key check |

Also touched: `Birdi/Services/AudioEngine.swift` (header comments at lines 5-8 and 52 become untrue), `Birdi/Views/Diagnostics/PreviewsAndTestsView.swift` (optional previews), `BirdiTests/AlarmKitLabTests.swift`, `BirdiTests/BedsideCoordinatorTests.swift`, `BirdiTests/AppBundleTests.swift`. No change is needed in `BirdiWidgets/`: it already prints the challenge line from metadata.

---

## Pattern Assignments: BirdiCore

### `Core/BackupChain.swift` (utility, transform)

**Analog:** `Core/WakeUpCheckTiming.swift` for constants in an enum plus a free function on absolute times.

`Packages/BirdiCore/Sources/BirdiCore/WakeUpCheckTiming.swift` lines 17-24:
```swift
/// Notification time (T + delay) and the backup alarm time (60 s after the notification) for a Wake-Up Check.
/// Both are elapsed offsets from an absolute instant, so `addingTimeInterval` is correct across DST.
public func wakeUpCheckTimes(originalFire: Date, delayMinutes: Int) -> (notifyAt: Date, alarmAt: Date) {
    let delay = WakeUpCheckTiming.normalizedDelay(delayMinutes)
    let notifyAt = originalFire.addingTimeInterval(Double(delay) * 60)
    let alarmAt = notifyAt.addingTimeInterval(WakeUpCheckTiming.alarmOffsetSeconds)
    return (notifyAt, alarmAt)
}
```

**Building derived occurrences, with caps:** copy how checks are made from primaries. A backup is the same shape with `kind: .backup` and the primary's `originalFireDate`.

`Packages/BirdiCore/Sources/BirdiCore/Resync.swift` lines 102-119:
```swift
        var checks: [Occurrence] = []
        for primary in candidates {
            if checks.count >= policy.maxWakeUpChecks { break }
            if kept.count + checks.count >= policy.maxScheduledAlarms { break }
            guard let spec = specByID[primary.alarmID], spec.wakeUpCheckEnabled else { continue }
            if handled.resolvedWakeUpChecks.contains(primary.ref) { continue }
            let times = wakeUpCheckTimes(originalFire: primary.fireDate, delayMinutes: spec.wakeUpCheckDelayMinutes)
            checks.append(
                Occurrence(
                    alarmID: primary.alarmID,
                    fireDate: times.alarmAt,
                    kind: .wakeUpCheck,
                    originalFireDate: primary.fireDate
                )
            )
        }
        result += checks
    }
```

Put the chain cap in `WindowPolicy` (`Core/OccurrenceCalculator.swift:5-17`) with a default value in `init`, so existing callers compile. Tests already build custom policies through `SchedulerHarness(policy:)`.

### `Core/ChallengeSession.swift` (model, transform)

**Analog:** `Core/WakeUpPrompt.swift`. One rule function decides, the caller passes `now`, and a second function gives the next moment to arm a timer for. The interval is closed at the start and open at the end, as HS-14 needs.

`Packages/BirdiCore/Sources/BirdiCore/WakeUpPrompt.swift` lines 44-58:
```swift
public func activeWakeUpChecks(
    entries: [ScheduledOccurrence],
    specs: [AlarmSpec],
    handled: HandledOccurrences,
    now: Date
) -> [ActiveWakeUpCheck] {
    let windows = unansweredCheckWindows(entries: entries, specs: specs, handled: handled).filter {
        // The start is the moment the original alarm rang, not the notification time. A person on Do Not
        // Disturb may never see the notification, and Birdi must still let them say they are up from inside
        // the app (user decision 2026-12-19, replacing the narrower start at the notification time).
        $0.originalFireDate <= now
            // The end is the follow-up time: the alarm rings then and the check is recorded as failed, so
            // "I'm up" must not be offered for it any more.
            && now < $0.followUpAt
    }
```

Key the record on `OccurrenceRef` (`Core/Occurrence.swift:9-17`). Decode every field with `decodeIfPresent` like the configs (`Core/Configs.swift:151-163`), so a later build can add fields.

### `Core/ShakeDetector.swift` (utility, streaming)

**Analog:** `Core/RingTracker.swift`: a `Sendable` struct, private state, one `mutating` ingest function, no clock.

`Packages/BirdiCore/Sources/BirdiCore/RingTracker.swift` lines 35-45:
```swift
    public mutating func ingest(_ live: [LiveAlarm], targets: [UUID: Date], now: Date) -> [Event] {
        var states: [UUID: LiveAlarmState] = [:]
        for alarm in live { states[alarm.id] = alarm.state }
        var events: [(id: UUID, event: Event)] = []

        // Targets that are alerting for the first time, or again after they ended.
        for (id, _) in targets where states[id] == .alerting && !alerting.contains(id) {
            alerting.insert(id)
            ended.remove(id)
            events.append((id, .began(id)))
        }
```

Guard non-finite samples the way `SlideToWakeMath` does (next excerpt).

### `Core/MantraMatcher.swift`, `Core/PhotoRules.swift` (utility, transform)

**Analog for pure enum rules:** a caseless `public enum` with `static let` thresholds and `static func`s that treat bad input as "no".

`Packages/BirdiCore/Sources/BirdiCore/ActiveAlarm.swift` lines 83-92:
```swift
    public static func progress(translation: Double, trackWidth: Double, knobWidth: Double) -> Double {
        let travel = trackWidth - knobWidth
        guard travel > 0, translation.isFinite else { return 0 }
        return min(max(translation / travel, 0), 1)
    }

    /// True once the knob is far enough along to stop the alarm. Anything short of it springs back.
    public static func isComplete(_ progress: Double) -> Bool {
        progress >= completionFraction
    }
```

**Analog for the photo date window:** `isImUpAvailable` in `Core/AlarmActions.swift:90-92`. Return an enum with one case per rejection text (too old, no date, future, unreadable) instead of a `Bool`; `BedsideEntryGate` in `Core/BedsideEntry.swift:55-62` shows the shape. The EXIF parser needs an injected `TimeZone`: BirdiCore never reads `TimeZone.current`.

### `Core/PhotoObjectCatalog.swift` (model, transform)

**Analog:** `PreAlarmLoop`, a fixed list with the picker order and a title per id.

`Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift` lines 116-126:
```swift
/// Pre-alarm soundscape loops (DEC-05): five shipped recordings, in picker order.
public enum PreAlarmLoop {
    public static let ids = ["gentle_birds", "soft_rain", "ocean_waves", "forest_stream", "morning_forest"]

    /// "morning_forest" becomes "Morning Forest".
    public static func title(for id: String) -> String {
        id.split(separator: "_")
            .map { word in word.prefix(1).uppercased() + word.dropFirst() }
            .joined(separator: " ")
    }
}
```

Object names and the "a mug or cup" forms cannot be derived from the id, so store them per entry. Unknown ids are replaced on validation as `Core/AlarmDraft.swift:80-82` does for loops. Pick the object with an injected random source and store it in the record (D-08).

### `Core/TapChallenge.swift` (utility, transform)

**Analog:** `Core/ClockDrift.swift:34-45`: a position that is a pure function of an index, bounded, never the same twice in a row. For the tap target return fractions of the field, as 03-UI-SPEC section 7 asks. `splitMix64` is private there (lines 48-54); share it or copy it.

### `Core/ChallengeText.swift` (utility, transform)

**Analog:** `Core/BedsideEntry.swift:90-125`: `public enum` with `static let` strings and `static func message(for:)` switches. Exact copy is pinned in Linux tests.

`Packages/BirdiCore/Sources/BirdiCore/BedsideEntry.swift` lines 120-125:
```swift
    public static func message(for notice: BedsideNotice) -> String {
        switch notice {
        case .pausedForBattery: pausedMessage
        case .alarmChanged: alarmChangedMessage
        }
    }
```

The notice type is a `String` raw-value enum so it can be stored (`:83-86`). Use the same for the reason of a switch to Tap.

### Modified: `Core/Configs.swift`, `Core/AlarmDraft.swift`

**Options list:** `SunriseConfig.durationOptions` (`Core/Configs.swift:25`). Add `HeavySleeperConfig.countOptions = [25, 50, 100, 200]` in the same place.

**Validation:** normalize in `validated()`, not in the decoder. `CoreTests/ConfigsTests.swift:66` and `:84` expect the decoder to return a count of 80 and 10 unchanged.

`Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift` lines 78-87:
```swift
        // nil means "no pre-alarm sound" and stays. Any other id must be a shipped loop; an alarm saved with a
        // loop that left the library later gets the default instead of a picker with nothing selected.
        if let loopID = audio.preAlarmSoundID, !PreAlarmLoop.ids.contains(loopID) {
            copy.audio.preAlarmSoundID = AudioConfig().preAlarmSoundID
        }

        copy.wakeUpCheckDelayMinutes = WakeUpCheckTiming.normalizedDelay(wakeUpCheckDelayMinutes)
        copy.heavySleeper.targetCount = max(heavySleeper.targetCount, 1)
        return copy
    }
```

Line 85 becomes "nearest option, the lower on a tie" (03-UI-SPEC section 1). A `HeavySleeperConfig.normalized()` called from here and from the occurrence record also solves trap 13. `validated()` must stay idempotent (`CoreTests/AlarmDraftTests.swift:155-168`).

### Modified: `Core/Reconcile.swift`

`Packages/BirdiCore/Sources/BirdiCore/Reconcile.swift` lines 106-115:
```swift
        } else if !isDue {
            vanished.append(entry)
        } else {
            switch occurrence.kind {
            case .primary:
                if !recordedPrimaries.contains(occurrence.ref) { dismissed.append(entry) }
            case .wakeUpCheck:
                if !resolvedWakeUpChecks.contains(occurrence.ref) { unanswered.append(entry) }
            }
        }
```

`case .backup: break`. A cancelled backup lands in `vanished`, which is not saved again, so it leaves the store on the next pass. It must also be absent from the desired set, or it is scheduled again.

### Modified: `Core/Resync.swift`

`Packages/BirdiCore/Sources/BirdiCore/Resync.swift` lines 128-142:
```swift
public func resyncPlan(desired: [Occurrence], scheduled: [ScheduledOccurrence]) -> ResyncPlan {
    let desiredKeys = Set(desired.map(\.key))

    var seen = Set<OccurrenceKey>()
    var toCancel: [ScheduledOccurrence] = []
    var unchanged: [ScheduledOccurrence] = []
    for entry in scheduled {
        let key = entry.occurrence.key
        if desiredKeys.contains(key), seen.insert(key).inserted {
            unchanged.append(entry)
        } else {
            // Not desired any more, or a duplicate of an entry already kept.
            toCancel.append(entry)
        }
    }
```

- The signature comparison belongs here. An entry with an old signature must stay live until its replacement is scheduled, so it needs its own bucket (for example `toReplace`) instead of `toCancel`.
- `toSchedule` is sorted by fire date at line 160. Keep backups in a separate list, or sort them last, so a chain never takes tomorrow's primary's place at the limit.
- `ResyncPlan.init` and `ScheduledOccurrence.init` are called from many tests. Give new parameters defaults.

### BirdiCore tests

**Header and fixtures** for every suite. `makeCalendar`, `makeDate` and `parts` are shared and live in `CoreTests/OccurrenceTests.swift:7-22`.

`Packages/BirdiCore/Tests/BirdiCoreTests/WakeUpPromptTests.swift` lines 1-14:
```swift
import Foundation
import Testing
@testable import BirdiCore

// Fixed zones and en_US throughout. Nothing here reads Date() or TimeZone.current.
//
// The check used in most tests: the alarm rings at 07:00, the delay is 5 minutes, so the "Are you up?"
// notification is due at 07:05:00 and the follow-up alarm rings at 07:06:00.

@Suite("Wake-Up Check prompt (CHK-02)")
struct WakeUpPromptTests {
    private let ny = makeCalendar("America/New_York")
    private let kolkata = makeCalendar("Asia/Kolkata")
    private let enUS = Locale(identifier: "en_US")
```

**Boundary tests:** copy `WakeUpPromptTests.swift:71-75` and `:101-106` for T, T+30 minus 1 s, and T+30.

**Many-iteration property test:** use for the 200 tap positions and for the chain simulation.

`Packages/BirdiCore/Tests/BirdiCoreTests/ClockDriftTests.swift` lines 19-27:
```swift
    @Test("every offset stays within the 8 point radius and never repeats the minute before")
    func boundedAndNeverTheSameTwiceInARow() {
        #expect(ClockDrift.radius == 8)
        for index in 0..<1000 {
            let offset = ClockDrift.offset(forMinute: index)
            #expect(offset.x * offset.x + offset.y * offset.y <= 64, "minute \(index) is outside the radius")
            #expect(offset != ClockDrift.offset(forMinute: index - 1), "minute \(index) repeats the one before")
        }
    }
```

Fold narrow spaces with `plain(_:)` (`WakeUpPromptTests.swift:19-23`) when a string holds a formatted time.

---

## Pattern Assignments: Scheduling

### `Birdi/Services/AlarmScheduler.swift` (service, batch)

**Exempting live entries from the diff:** the check retention rule is the model for an active chain. Decide it from the occurrence record, not from the alarm's spec, so a one-time alarm that switched itself off keeps its chain.

`Birdi/Services/AlarmScheduler.swift` lines 335-344:
```swift
        if includeWakeUpChecks {
            let checkSpecs = Dictionary(specs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            plan.toCancel.removeAll { entry in
                let occurrence = entry.occurrence
                return occurrence.kind == .wakeUpCheck
                    && occurrence.originalFireDate <= passNow
                    && checkSpecs[occurrence.alarmID]?.wakeUpCheckEnabled == true
                    && !handled.resolvedWakeUpChecks.contains(occurrence.ref)
            }
        }
```

**Schedule, record, save, and stop at the limit:** the chain loop runs after this one and copies it.

`Birdi/Services/AlarmScheduler.swift` lines 374-395:
```swift
        for occurrence in plan.toSchedule {
            let request = makeRequest(
                for: occurrence,
                alarm: alarmsByID[occurrence.alarmID],
                spec: specsByID[occurrence.alarmID]
            )
            let id = UUID()
            do {
                try await engine.schedule(id: id, request: request)
                entries.append(ScheduledOccurrence(alarmKitID: id, occurrence: occurrence))
                store.save(entries)
            } catch AlarmEngineError.maximumLimitReached {
                // Keep what is already scheduled (the nearest first) and stop adding more.
                lastIssue = .limitReached(scheduled: entries.count)
                break
            } catch AlarmEngineError.notAuthorized {
                authorization = .denied
                break
            } catch {
                lastIssue = .engine(String(describing: error))
            }
        }
```

- **Replacements:** schedule the new alarm here first, then cancel the old one. Today all cancels run before any schedule (lines 351-356).
- **Hooks:** inject the record and signature inputs as closures with safe defaults, like `handledProvider` (line 64) and `orphanExclusions` (line 66). `SchedulerHarness` then keeps working unchanged.
- **Unreadable data:** a failed read ends the pass untouched (lines 280-294). An occurrence record that cannot be read must cancel nothing (03-RESEARCH, Security Domain). Note that `ScheduledOccurrenceStore.load()` does not separate "missing" from "corrupt", so the new store should.
- **Waiting on a pass:** `afterResync` runs inside the pass and must not wait for `resyncAll` (lines 79-82). The coordinator starts resyncs in their own `Task`, as `BedsideCoordinator.swift:360` does.

**Request content:** `makeRequest` (lines 443-471). A backup uses the primary's branch. `sunriseTime` is computed from `occurrence.fireDate` at line 459 and must use `originalFireDate` for backups.

### `Birdi/Services/AlarmKitEngine.swift` (service, request-response)

`Birdi/Services/AlarmKitEngine.swift` lines 101-112:
```swift
    /// iOS 26.1 and later add the initializer without a stop button, because the system supplies one. iOS 26.0
    /// only has the initializer that asks for a stop button, so that is what runs there.
    nonisolated private static func makeAlert(title: String) -> AlarmPresentation.Alert {
        let resource = LocalizedStringResource(stringLiteral: title)
        if #available(iOS 26.1, *) {
            return AlarmPresentation.Alert(title: resource)
        }
        return AlarmPresentation.Alert(
            title: resource,
            stopButton: AlarmButton(text: "Stop", textColor: .white, systemImageName: "stop.circle")
        )
    }
```

Add `hasChallenge` and keep both availability branches. `request.metadata.hasChallenge` already reaches `schedule` (line 28), so `EngineAlarmRequest` may need no new field. `secondaryIntent` goes into the `.alarm(...)` configuration at lines 37-41. `makeAlert` is `private`; make it internal so `AlarmKitEngineTests` can check the button without scheduling. AlarmKit types stay inside this file.

### `Birdi/Services/ChallengeSessionStore.swift` (store, CRUD)

**Analog:** `ScheduledOccurrenceStore`: a struct over injected `UserDefaults`, a versioned key, sorted keys, stable order.

`Birdi/Services/ScheduledOccurrenceStore.swift` lines 21-35:
```swift
    /// The stored entries, or an empty list when nothing is stored or the bytes cannot be decoded.
    func load() -> [ScheduledOccurrence] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([ScheduledOccurrence].self, from: data)) ?? []
    }

    /// Writes the entries sorted by fire date, then alarm ID, then kind, then AlarmKit ID, so the same set
    /// always produces the same bytes.
    func save(_ entries: [ScheduledOccurrence]) {
        let sorted = entries.sorted(by: Self.order)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(sorted) else { return }
        defaults.set(data, forKey: key)
    }
```

Differences: skip one bad record instead of losing all (`LossyEntry`, `Core/SoundCatalog.swift:67-85`), and report corrupt data. Use a key in the same style, for example `birdi.challengeSessions.v1`. Tests: `ScheduledOccurrenceStoreTests.swift:31-60` (missing, corrupt, round trip).

---

## Pattern Assignments: Coordination

### `Birdi/Services/ChallengeCoordinator.swift` (service, event-driven)

**Analog:** `Birdi/Services/WakeUpPromptCoordinator.swift`. Copy these parts:

| Part | Lines |
|------|-------|
| `@MainActor @Observable final class`, `private(set)` state, weak `services`, injected `Sleeper` | 33-75 |
| One `evaluate()` that is the only writer of the published state, never awaits, and changes it only when different | 96-143 |
| Scene phases: act on `.active` and `.background`, ignore `.inactive` | 151-160 |
| `isConfirming` guard with `defer` around an async answer | 193-204 |
| Exactly one armed timer | 230-255 |

`Birdi/Services/WakeUpPromptCoordinator.swift` lines 230-249:
```swift
    private func arm(_ wanted: ArmedTimer?, now: Date) {
        guard wanted != armed else { return }
        expiryTask?.cancel()
        expiryTask = nil
        startTask?.cancel()
        startTask = nil
        armed = wanted
        guard let wanted else { return }

        let seconds = max(1, wanted.moment.timeIntervalSince(now))
        let sleep = self.sleep
        let task = Task { @MainActor [weak self] in
            await sleep(seconds)
            guard !Task.isCancelled, let self else { return }
            // Forget this timer first, so the evaluation below arms a fresh one if the wake came early.
            self.armed = nil
            self.expiryTask = nil
            self.startTask = nil
            self.evaluate()
        }
```

Use it for the 30 minute deadline. For the once-a-second "cancel the next backup" check use the session's tick loop.

`Birdi/Services/BedsideSession.swift` lines 209-218:
```swift
    private func startTickLoop() {
        let sleep = environment.tickSleep
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                // `self` is only held for the tick itself, not across the wait.
                guard let wait = self?.runLoopTick() else { return }
                await sleep(wait)
            }
        }
    }
```

**Environment struct:** group the hardware seams like `BedsideEnvironment` (`BedsideSession.swift:10-53`), with silent fakes as defaults and `static func live()`.

**`.background` to `.active` versus `.inactive` to `.active`** (03-RESEARCH, "D-02 trap"): `BedsideSession.isSuspended` is set only in `.background` and read in `.active` (`BedsideCoordinator.swift:232-252`). Do the same with a "was in background" flag, which starts true for a cold launch.

**Writing the `WakeRecord`:** upsert before the first `await`. The recorder may already have inserted the row when Stop was pressed (`AlarmEventRecorder.swift:79-93`), or it finds yours later and leaves it.

`Birdi/Services/WakeUpCheckCoordinator.swift` lines 172-192:
```swift
        let record: WakeRecord
        if let existing {
            record = existing
        } else {
            // The primary has rung but its record is not written yet. The recorder finds this row by alarm
            // and time later and adds nothing to it.
            record = WakeRecord(
                alarmID: payload.alarmID,
                scheduledTime: payload.originalFireDate,
                dismissedTime: payload.originalFireDate,
                dismissedEarly: false
            )
            context.insert(record)
        }
        record.wakeUpCheckPassed = true
        do {
            try context.save()
            lastSaveError = nil
        } catch {
            lastSaveError = error.localizedDescription
        }
```

**Completion order:** mark the record done and save it, write the `WakeRecord`, stop the ringing alarm with `engine.stop`, cancel the chain with `engine.cancel`, then resync in a separate `Task`.

**Notices** kept across a relaunch: `BedsideCoordinator.swift:180-187` (one stored raw value) or `WakeUpCheckCoordinator.swift:252-259` (list of dismissed keys, capped at 50).

### `Birdi/Services/BedsideCoordinator.swift` (service, event-driven)

**The line that must change:** the route closes with the ring.

`Birdi/Services/BedsideCoordinator.swift` lines 314-321:
```swift
                // Whoever stopped it (Birdi, AlarmKit's banner, the Lock Screen), the view closes without
                // waiting for the slide (D-12). If Bedside Mode is still running, because the alarm that rang
                // was not the one it waits for, the route goes back to it: a dimmed phone that cannot lock
                // is never left with no screen.
                if activeAlarmInfo?.alarmKitID == id {
                    setRoute(session == nil ? nil : .bedside)
                }
            }
```

Ordinary alarms keep this. For a Heavy Sleeper occurrence with an unfinished challenge the challenge route takes over when the ring ends.

- **Route funnel:** `setRoute(_:)` (lines 217-220) is the only place the route is assigned and it blocks the "Are you up?" prompt. A challenge must go through it, or call `setCoverBlocked` itself.
- **Ending Bedside Mode:** a stop of the Bedside alarm calls `exitBedside(.alarmStopped)` (lines 308-309) and restores the brightness. 03-UI-SPEC keeps 1.0 until the challenge closes, so this exit has to wait for a Heavy Sleeper alarm.
- **`slideToWake()`** (lines 354-361): add the refusal to its `guard`.
- **Pre-alarm sound:** `session?.stopAudio()` at line 302 comes before anything else. Do the same when a challenge opens (D-02).
- **Several alerting alarms:** `handleLive` receives the full live list. Stop the older ones through `services.engine.stop`, and filter out Lab IDs as lines 288 and 310 do.

### `Birdi/Services/BedsideSession.swift` (service, event-driven)

`Birdi/Services/BedsideSession.swift` lines 472-481:
```swift
    func imUp() async {
        guard isActive, !isEndingByUser, let services, let alarm = alarm() else { return }
        isEndingByUser = true
        let worked = await services.library.imUp(alarm, occurrence: fireDate)
        if worked {
            exit(.imUp)
        } else {
            isEndingByUser = false
        }
    }
```

For a Heavy Sleeper alarm, open the early challenge instead. `isEndingByUser` stops the tick from treating the removed alarm as changed (`wasAlarmRemoved`, lines 350-357), so set it before the completing `library.imUp` call. "Keep alarm on" can reuse `restartAudio()` (lines 270-274) after `stopAudio()`.

### `Birdi/Services/AlarmLibrary.swift`, `AlarmLibrary+Actions.swift` (service, CRUD)

**Refusal pattern:** a guard at the top, changing nothing.

`Birdi/Services/AlarmLibrary+Actions.swift` lines 49-51:
```swift
    func imUp(_ alarm: WakeAlarm, occurrence fireDate: Date) async -> Bool {
        let now = scheduler.now()
        guard isImUpAvailable(now: now, fireDate: fireDate, spec: alarm.spec) else { return false }
```

- Guard `update` (line 39), `setEnabled` (47), `delete` (56), `skipNext` (`+Actions` 24), and also `undoSkip` (37), which 03-RESEARCH does not list. Turning ringing off is separate (trap 4).
- `update`, `setEnabled`, `delete` and `skipNext` return nothing today. The UI needs to show the refused alert, so return a `@discardableResult Bool` or publish the refusal.
- Tests build `AlarmLibrary(modelContext:scheduler:)` directly (`AlarmLibraryTests.swift:9-11`). Inject the lock as a closure property that defaults to "not locked", like the scheduler's hooks.
- `imUp` is called after an early challenge too. It must refuse a Heavy Sleeper alarm whose challenge is not completed (D-06), so a view cannot bypass the rule.
- `clearExpiredSkips()` is housekeeping and stays unlocked.

### `Birdi/App/AppServices.swift` (provider), `Birdi/App/BirdiApp.swift`

`Birdi/App/AppServices.swift` lines 194-199:
```swift
        let prompts = WakeUpPromptCoordinator(services: services)
        services.wakeUpPrompts = prompts
        scheduler.afterResync = { [weak coordinator, weak prompts] entries in
            await coordinator?.sync(entries: entries)
            prompts?.evaluate()
        }
```

- Store the coordinator as `@ObservationIgnored private(set) var ...!`, set once in `make` (lines 29-40).
- `make(...)` takes each seam as an optional parameter, and nil means the fake (lines 108-122, 188). `live()` passes the real ones (lines 76-88). `forTestHost()` needs no change if nil means a fake.
- Build the store before the scheduler runs a pass, and hook it in next to `orphanExclusions` (line 160).
- `ringObserver` has one owner (line 215). Forward from there instead of adding a third hook.
- **Launch:** the `.task` in `BirdiApp.swift:27-39` waits for the notification permission before the first pass. Evaluate the challenge before that `await`, beside `recoverIfNeeded()` (line 33), so Home does not flash. Scene phases are forwarded at lines 41-46.

### `Birdi/Services/ChallengeNotifier.swift` (service, event-driven)

**Analog:** `WakeUpCheckNotifier.swift`: protocol, `UNUserNotificationCenter` implementation, fake.

`Birdi/Services/WakeUpCheckNotifier.swift` lines 143-164:
```swift
    func add(_ check: CheckNotification) async throws {
        let content = UNMutableNotificationContent()
        content.title = "Are you up?"
        content.body = "Tap I'm up so your Wake-Up Check alarm stays quiet."
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = check.userInfo
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, check.notifyAt.timeIntervalSinceNow),
            repeats: false
        )
        let request = UNNotificationRequest(identifier: check.id, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func remove(ids: Set<String>) {
        guard !ids.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Array(ids))
        // A check that was already shown and answered should not linger in Notification Center.
        center.removeDeliveredNotifications(withIdentifiers: Array(ids))
    }
```

- Use an id prefix that does not start with `wakeupcheck.` (line 56): `sync` deletes unknown ids under it.
- Never ask for permission here. `TimeZoneNoticeNotifier.swift:7-15` is the "never prompts" form.
- A tap on this notification carries no Wake-Up Check payload, so `AppDelegate.handle` ignores it at line 121 and Birdi simply opens. No delegate change is needed.

---

## Pattern Assignments: Hardware Seams and Intent

### `Birdi/Services/Challenges/*` (service, protocol + real + fake in one file)

**Analog:** `Birdi/Services/BatteryMonitor.swift`. Header comment naming the seam, a small `@MainActor` protocol, a thin real class that maps system types to BirdiCore values, and a fake that behaves like the real one when misused.

`Birdi/Services/BatteryMonitor.swift` lines 39-62:
```swift
/// In-memory battery used by tests and previews. Like the real one it tells nothing while monitoring is off,
/// so a read that forgot `start()` shows up in a test.
@MainActor
final class FakeBattery: BatteryMonitoring {
    /// What `read()` reports while monitoring is on.
    var reading: BatteryReading
    private(set) var isMonitoring = false

    nonisolated init(reading: BatteryReading = .unknown) {
        self.reading = reading
    }

    func start() {
        isMonitoring = true
    }

    func stop() {
        isMonitoring = false
    }

    func read() -> BatteryReading {
        isMonitoring ? reading : .unknown
    }
}
```

The `nonisolated init` lets a fake be a default value in a non-isolated struct such as `BedsideEnvironment`.

| File | Also copy |
|------|-----------|
| `ShakeSource` | A callback `var onSample: ((...) -> Void)?` as `onInterruption` does in `AudioEngine.swift:46`; the fake gets an `emit(...)` like `AudioEngine.swift:273-275` |
| `ChallengePermissions` | Two functions: read the status, and request. Editor calls request; ring time only reads. Shape: `WakeUpCheckNotifier.swift:86-90`. Request only from "not determined", as `WakeUpCheckCoordinator.swift:69-78` does |
| `MantraListener` | Interruption observers with `queue: .main` and `MainActor.assumeIsolated` (`AudioEngine.swift:140-158`); deactivate with `.notifyOthersOnDeactivation` (line 111); the legacy notification is kept on purpose for Xcode 26 (line 144) |
| `CameraSource`, `PhotoClassifier` | Seam shape only. No capture or Vision code exists |

`Birdi/Services/AudioEngine.swift` lines 145-150:
```swift
        let interruptions = center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: session, queue: .main
        ) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated { self?.interrupted(type: type) }
        }
```

Audio taps, capture and motion callbacks run off the main actor. `AppDelegate.swift:55-62` records a crash caused by a completion that resumed on the wrong thread. Copy plain values out of the callback, then hop to the main actor.

### `Birdi/Intents/OpenChallengeIntent.swift` (controller, request-response)

No App Intent exists in the repo. Use the code in 03-RESEARCH Pattern 4. The project rule to keep is how outside input is handled: parse, ignore what does not parse, then ask the one rule.

`Birdi/Services/WakeUpPromptCoordinator.swift` lines 166-170:
```swift
    func notificationTapped(_ payload: WakeUpCheckPayload) {
        let ref = OccurrenceRef(alarmID: payload.alarmID, originalFireDate: payload.originalFireDate)
        snoozed.remove(ref)
        evaluate(preferring: ref)
    }
```

- The intent never stops, cancels or completes anything by its id. An unknown id, such as a Lab alarm's, opens Birdi and nothing else.
- `perform()` may run before the first scene. Services live in `AppDelegate` (`AppDelegate.swift:15-31`), so the launch request needs a holder that the coordinator reads in `evaluate()`.

---

## Pattern Assignments: Views

### `Birdi/Views/Bedside/ActiveAlarmWindow.swift` (component, event-driven)

`Birdi/Views/Bedside/ActiveAlarmWindow.swift` lines 99-106:
```swift
    private func sync() {
        if case .activeAlarm(let info)? = coordinator.route {
            let coordinator = coordinator
            alarmWindow.show(info, onSlideToWake: { Task { await coordinator.slideToWake() } })
        } else {
            alarmWindow.hide()
        }
    }
```

- Add the challenge as one more route, or pass a content value to `show`. Keep one window: `host.rootView = content` (lines 35-38) already swaps content without closing, which gives the crossfade a place to live.
- Without a scene `show` does nothing, and `.active` tries again (lines 91-96). Keep that.
- `show` always fades in (lines 54-56). Opening from "Open challenge" must be immediate, so add an `animated` parameter.
- The window is never the key window (line 10). `PhotosPicker` presentation from it is unproven (03-UI-SPEC, unresolved).

### `ActiveAlarmView.swift` and `Birdi/Views/Challenge/*` (component, event-driven)

**Views take plain values and closures,** so previews and tests can show them. No challenge view reads `AppServices`.

`Birdi/Views/Bedside/ActiveAlarmView.swift` lines 28-36:
```swift
    var body: some View {
        let parts = ActiveAlarmText.timeParts(fireDate, calendar: calendar, locale: locale)
        ZStack {
            Self.background.ignoresSafeArea()

            // The ScrollView keeps Slide to Wake reachable at large text sizes and on iPad landscape.
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
```

`Birdi/Views/Bedside/ActiveAlarmView.swift` lines 62-82:
```swift
                        Color.clear.frame(height: 32)

                        // The challenge slot (D-11). It renders nothing and takes no height in Phase 2.
                        // Phase 3 inserts the Heavy Sleeper challenges here, before Slide to Wake.
                        EmptyView()

                        Spacer(minLength: 32)

                        SlideToWake(onComplete: onSlideToWake)
                            .padding(.bottom, 48)
                    }
                    .padding(.horizontal, 24)
                    .frame(maxWidth: Self.maxContentWidth)
                    .frame(minHeight: proxy.size.height)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
    }
```

- Colors: `ActiveAlarmView.background`, `.ink`, `.knobColor` (lines 16-20). Do not define them again.
- The ringing screen fills the slot at line 66 and replaces `SlideToWake` with Start challenge. `PreviewsAndTestsView.swift:64-68` calls this initializer, so give new parameters defaults.
- Moving Tap: fade, not slide. The Reduce Motion crossfade in `BedsideView.swift:126-136` uses a changing `.id`, but the UI contract wants the button to keep its identity for VoiceOver, so animate opacity instead.

### `Birdi/Views/Challenge/EscapeHatch.swift` (component, event-driven)

**Analog:** `SlideToWake.swift`: sizes as `static let`, a private "reported once" flag, haptic by trigger, and one accessibility element with its own action.

`Birdi/Views/Bedside/SlideToWake.swift` lines 56-65:
```swift
        .frame(height: Self.trackHeight)
        .sensoryFeedback(.success, trigger: completions)
        // One button for VoiceOver and Switch Control: the drag cannot be done with those, so a double tap
        // completes it (UI-SPEC accessibility). It is the same completion the drag reaches.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ActiveAlarmText.slideTitle)
        .accessibilityHint("Stops the alarm.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { complete() }
    }
```

The accessibility action here must start the 5 seconds and not complete at once. For a late wait after a release, use the generation counter from `BedsideSession.peek()` (lines 413-426).

### `Birdi/Views/Editor/HeavySleeperSection.swift` (component, event-driven)

**Analog:** `WakeUpCheckSection.swift`: binds the draft only, asks for permission on change, turns itself back when refused.

`Birdi/Views/Editor/WakeUpCheckSection.swift` lines 36-48:
```swift
        .task {
            // The user may have changed the permission in iOS Settings since the app last looked.
            await coordinator.refreshAuthorization()
        }
        .onChange(of: draft.wakeUpCheckEnabled) { _, isOn in
            guard isOn, coordinator.authorization == .notDetermined else { return }
            Task {
                let answer = await coordinator.requestAuthorization()
                if answer == .denied {
                    draft.wakeUpCheckEnabled = false
                }
            }
        }
```

- `onChange` without `initial: true` does not run on opening, so a saved Mantra alarm never prompts. Attach it to `draft.heavySleeper.challengeType` and to `usePrivacyPhotoPicker`.
- The user can change the type again while the prompt is open. Check the type is still the one asked for before switching to Tap.
- Pickers: `SunriseAudioSections.swift:21-25`. Open Settings: `ScheduleStatusBanner.swift:46-50`.
- The speech download continues after the sheet closes, so its state belongs in a service, not in `@State`.
- Object list rows: whole-row button with `.accessibilityAddTraits(isOn ? .isSelected : [])` (`AlarmEditorView.swift:92-103`).

`Birdi/Views/Editor/AlarmEditorView.swift` lines 41-46:
```swift
            Form {
                scheduleSection
                SunriseSection(draft: $draft)
                AudioSection(draft: $draft, catalog: services.catalog)
                WakeUpCheckSection(draft: $draft)
                if case .edit = mode {
```

`save()` (lines 139-156) and `delete()` (158-165) always dismiss. With a refusal from the library they must show the alert and keep the draft.

### Home and Settings

**Notice layout:** `Birdi/Views/Home/ChallengeNoticesView.swift` copies this and is added after line 41 of `AlarmsHomeView.swift`.

`Birdi/Views/Home/BedsideNoticeView.swift` lines 11-29:
```swift
        if let notice = services.bedside.notice {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: icon(for: notice))
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Text(BedsideEntryText.message(for: notice))
                        .font(.subheadline)
                    Button(BedsideEntryText.dismissNoticeTitle) {
                        services.bedside.dismissNotice()
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
            .background(.thinMaterial)
            .accessibilityElement(children: .contain)
        }
```

| File | Pattern to follow |
|------|-------------------|
| `NextAlarmCardModel.swift` | Put "needs a challenge" and "locked" in the model with defaulted parameters in `make` (lines 44-53), so existing tests compile. After T the card's alarm is usually tomorrow's occurrence of the same repeating alarm, and a rung one-time alarm gives no card. Match on `upcomingAlarmID` |
| `NextAlarmCard.swift` | I'm Up button at lines 49-58; hint line styled like lines 102-105, hidden from VoiceOver because it repeats the hint |
| `AlarmRowView.swift` | Toggle binding calls the library (lines 35-42); add `.disabled` for a locked alarm |
| `AlarmsHomeView.swift` | `.onDelete` covers all rows (line 100), so add `.deleteDisabled` per row; `skipButton` (lines 125-141) returns `EmptyView` when nothing is offered |
| `SettingsView.swift` | `ringBinding` (lines 63-71) and `applyRingSetting` (lines 9-12) both write the setting. Refuse in `applyRingSetting` and remove the extra write, or the toggle bypasses the lock |

---

## Pattern Assignments: Lab Probe (first plan, D-15)

**Files:** `Birdi/Diagnostics/AlarmKitLab.swift`, `Birdi/Views/Diagnostics/AlarmKitLabView.swift`, `BirdiTests/AlarmKitLabTests.swift`

`Birdi/Diagnostics/AlarmKitLab.swift` lines 139-148:
```swift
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
```

**`scheduleBurst(count: 6, spacingMinutes: 1)` already is probe P1 and P2.** Only a button is missing. Add to the "Timing" section in `AlarmKitLabView.swift:38-46`.

| Probe | What to add |
|-------|-------------|
| P1, P2 | A button that calls the burst with 6 and 1 |
| P3 | The same with Birdi open, plus an option in `pollLive()` (lines 227-240) to stop older alerting lab alarms through `engine.stop` |
| P4 | A lab alarm with `hasChallenge: true` metadata. `scheduleLabAlarm` hard-codes `BirdiAlarmMetadata(label: "Lab")` (line 388). This needs the intent and the engine button, so either they belong in the probe plan or P4 waits |
| P5 | Schedule, wait, then `engine.cancel` 10, 5 or 2 s before. Only cancel ids from `LabRegistry` |
| P6 | Manual |

Rules to keep: register the ID before scheduling (lines 381-383), remove it on failure (397), never touch the occurrence store. Several alerting lab alarms are ignored by `BedsideCoordinator` on purpose, so the Lab screen itself must do the stopping. Test: `AlarmKitLabTests.swift:236-247`.

---

## Pattern Assignments: App Tests

**Rig:** `BedsideCoordinatorTests.swift:10-74`, or `WakeUpPromptCoordinatorTests.swift:17-116` with a controlled sleeper. All start Monday 2026-12-21 12:00 New York, so the default alarm rings Tuesday 07:00.

`BirdiTests/BedsideCoordinatorTests.swift` lines 61-70:
```swift
        let services = AppServices.make(
            engine: engine,
            inMemory: true,
            defaults: defaults,
            isPad: false,
            wakeUpNotifier: notifier,
            bedsideEnvironment: environment,
            now: { clock.now },
            calendar: { calendar }
        )
```

**Force-quit and relaunch (HS-14):** build a second rig on the first rig's `defaults` (lines 47-52). SwiftData is in memory, so the alarm row does not carry over. That suits the rule "from stored data only", but a test that needs the alarm must insert it again.

**Ringing in a test:**

`BirdiTests/ActiveAlarmWindowTests.swift` lines 73-83:
```swift
    private func ring(_ rig: Rig, _ entry: ScheduledOccurrence) async {
        rig.clock.now = rig.tuesday7
        rig.engine.setState(.alerting, for: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
    }

    /// Stops the ring the way AlarmKit's banner does: the alarm leaves the live set.
    private func stopInAlarmKit(_ rig: Rig, _ entry: ScheduledOccurrence) async {
        await rig.engine.cancel(id: entry.alarmKitID)
        await rig.engine.emitLiveAlarms()
    }
```

- `FakeAlarmEngine` records `cancelledIDs`, `stoppedIDs` and `scheduleCallCount`, and `limit` plays AlarmKit's limit (`AlarmEngine.swift:62-73`). The stop-versus-cancel rule can be asserted directly. It does not record the order of schedule and cancel across calls, so add a call log to test "replacement first".
- `SleepGate` is `private` in `WakeUpPromptCoordinatorTests.swift:730-746`. Make it internal or copy it.
- `waitUntil` is shared (`AlarmSchedulerTests.swift:601-608`).
- Resync safety: add chain cases beside `ResyncSafetyTests.swift:175` and `:291` (failed reads cancel nothing).
- Regression to add: a resync that runs while the one-time alarm's chain is active keeps every remaining backup.

---

## Pattern Assignments: Config, Guards and CI

### `project.yml`

Lines 38-41 hold the usage strings. Replace line 41, add `NSSpeechRecognitionUsageDescription` and `NSCameraUsageDescription` beside it with the copy from 03-UI-SPEC, and correct the comment at lines 39-40 ("Birdi never uses the microphone input"). `sources: [Birdi]` is recursive, so new folders need no change here.

### `scripts/check_guards.sh`, guard 14

`scripts/check_guards.sh` lines 233-236:
```bash
AUDIO_ENGINE="Birdi/Services/AudioEngine.swift"
matches="$(swift_grep 'AVAudioSession|AVAudioPlayer' Birdi \
  | grep -v "^${AUDIO_ENGINE}:" \
  | grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' || true)"
```

Exempt exactly `Birdi/Services/Challenges/MantraListener.swift` and update the comment at lines 226-232. The Bluetooth and mixing checks at lines 237-245 read only `AudioEngine.swift`; run them over the new file too. The pattern does not match `AVAudioApplication` or `AVAudioEngine`. The script must stay safe for BSD grep and bash 3.2.

Other guards that new code will meet:

| Guard | Rule |
|-------|------|
| 1 | BirdiCore imports only Foundation |
| 2 | No `URLSession` or `import Network`. The speech download uses `AssetInventory`, which is fine |
| 3 | No em dash in Swift, comments included |
| 11 | No `(try? ...) ?? []` in `AlarmScheduler.swift` or `AlarmKitEngine.swift`, and no `.liveAlarms(` in the scheduler |
| 12 | `PreviewsAndTestsView.swift` may not name real services. Challenge previews need views that take plain values |
| 13 | No `UIScreen.main` |

### `.github/workflows/ci-macos.yml`

`.github/workflows/ci-macos.yml` lines 107-109:
```yaml
          USAGE="$(plutil -extract NSAlarmKitUsageDescription raw "$APP/Info.plist")"
          test -n "$USAGE" || { echo "NSAlarmKitUsageDescription is empty"; exit 1; }
          echo "NSAlarmKitUsageDescription: $USAGE"
```

Loop this over the microphone, speech and camera keys. Mirror it in `AppBundleTests.swift:17-20`. `deploy.yml` checks no usage keys.

---

## Shared Patterns

### Time is an input
**Source:** `AlarmScheduler.now` and `calendar` (`Birdi/Services/AlarmScheduler.swift:94-97`)
**Apply to:** all new services and rules. BirdiCore functions take `now:`. Services read `services.scheduler.now()`, never `Date()`. Waits go through an injected `Sleeper` (`WakeUpPromptCoordinator.swift:37`, `:78-80`).

### One rule, asked again
**Source:** `Birdi/Services/WakeUpPromptCoordinator.swift:16-32`
**Apply to:** the coordinator, intent, launch, lock and Home. No caller remembers a tap; every route calls `evaluate()`.

### Seam with a fake that is the default
**Source:** `Birdi/Services/AlarmEngine.swift:30-44`, `BatteryMonitor.swift`, `BedsideSession.swift:10-53`
**Apply to:** motion, microphone, camera, classifier, permissions, notifier. Protocol, real type and fake share one file. Only `AppServices.live()` builds the real one.

### Ownership and lifetime
**Source:** `Birdi/Services/BedsideCoordinator.swift:41-70`
**Apply to:** new coordinators. `@MainActor @Observable final class`, `private(set)` for published state, `@ObservationIgnored private weak var services`.

### Saving errors
**Source:** `Birdi/Services/AlarmLibrary.swift:62-69`
**Apply to:** every SwiftData write.
```swift
    func save() {
        do {
            try modelContext.save()
            lastSaveError = nil
        } catch {
            lastSaveError = error.localizedDescription
        }
    }
```

### Untrusted input
**Source:** `WakeUpCheckPayload.init?(userInfo:)` (`Birdi/Services/WakeUpCheckNotifier.swift:31-51`) and the checks in `confirm` (`WakeUpCheckCoordinator.swift:142-170`)
**Apply to:** intent ids, EXIF, stored records. AlarmKit IDs to cancel come only from the local store.

### Ringing alarms are never cancelled
**Source:** `Core/Reconcile.swift:21-26`; `FakeAlarmEngine.stop` and `cancel` (`AlarmEngine.swift:103-115`)
**Apply to:** the scheduler, coordinator and Lab. `stop` for a ringing alarm, `cancel` for a future one, resync afterwards.

### Copy
**Source:** `Core/BedsideEntry.swift:88-125`
**Apply to:** every string in the 03-UI-SPEC contract. Words live in BirdiCore and are tested on Linux.

### Comments
Types and non-obvious rules carry `///` comments that give the reason and the requirement or decision ID. Match that density in new files.

## No Analog Found

Use 03-RESEARCH.md for the system API part of these. The protocol, fake and wiring still follow the seam pattern above.

| File | Role | Data Flow | Reason | Use Instead |
|------|------|-----------|--------|-------------|
| `Birdi/Intents/OpenChallengeIntent.swift` | controller | request-response | No App Intent in the repo | Research Pattern 4 |
| `Birdi/Services/Challenges/MantraListener.swift` | service | streaming | No microphone or Speech code; existing audio only plays | Research Pattern 5 |
| `Birdi/Services/Challenges/PhotoClassifier.swift` | service | request-response | No Vision or ImageIO code | Research Patterns 7 and 8 |
| `Birdi/Services/Challenges/CameraSource.swift` | service | streaming | No capture session or preview layer | Research Pattern 7 |

Also without a precedent inside otherwise covered files: `PhotosPicker`, `AVCaptureVideoPreviewLayer` in a `UIViewRepresentable`, `ProgressView`, `DisclosureGroup`, and turning off Shake to Undo.

## Metadata

**Analog search scope:** `Birdi/`, `BirdiTests/`, `BirdiWidgets/`, `Packages/`, `scripts/`, `.github/workflows/`, `project.yml`
**Files read:** about 65, all git-tracked
**Not verified:** nothing was compiled or run. There is no local Swift, so notes about what compiles come from reading the code
**Pattern extraction date:** 2026-12-26

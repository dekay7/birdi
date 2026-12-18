---
phase: 01-core-alarm-engine-local-data
plan: 15
subsystem: diagnostics
tags: [alarmkit, diagnostics, spike, swiftui, userdefaults, avfoundation, caf, xctest, macos-ci]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "AlarmEngine, FakeAlarmEngine, EngineAlarmRequest, AlarmEngineError.maximumLimitReached, AlarmScheduler.orphanExclusions and scheduledEntries, SchedulerHarness (01-09); SoundCatalog with kind spike (01-04); generate_tones.py and check_sounds.py (01-02); BirdiAlarmMetadata (01-06)"
provides:
  - "LabRegistry and LabEntry: the lab's own list of AlarmKit IDs in UserDefaults key birdi.lab.alarmIDs.v1, corrupt data reads as empty"
  - "AlarmKitLab: variants, scheduleTest, scheduleBurst, probeLimit, cancelAllLabAlarms, pollLive, prepareLibrarySounds, reportText"
  - "AlarmKitLabView: the lab screen (not yet reachable from the app; plan 01-13 adds the Settings entry)"
  - "generate_tones.py --spike and four bundled spike variants (big-endian CAF 20 s, little-endian CAF 20 s, big-endian CAF 45 s, PCM WAV 20 s) listed in sounds.json as kind spike, CC0-1.0"
  - "check_sounds.py accepts .wav only for kind spike"
affects: [01-13, 01-16]

estimate:
  tokens: 50000
  raw_tokens: 50000
  tasks: 2
  confidence: low
actuals:
  tokens: 14884
  tasks: 2
  commits: 2
plan_head_before: f4b46f4d498eff2bea7efd7c8c680b2dbed20f96
plan_head_after: 8847c048bb937a93e570ab46268dc1da0ef11ccd

tech-stack:
  added: []
  patterns:
    - "The lab owns its alarm IDs in a registry apart from the occurrence store; the scheduler is told about them only through orphanExclusions, and the lab cancels only registry IDs"
    - "An ID is registered before it is scheduled, so a resync that runs in between already leaves it alone, and removed again if scheduling fails"
    - "AAC test file is written with AVAudioFile after a plain linear-interpolation resample to 44.1 kHz, which avoids an AVAudioConverter callback under Swift 6 sending checks"

key-files:
  created:
    - Birdi/Diagnostics/LabRegistry.swift
    - Birdi/Diagnostics/AlarmKitLab.swift
    - Birdi/Views/Diagnostics/AlarmKitLabView.swift
    - BirdiTests/AlarmKitLabTests.swift
    - Birdi/Resources/Sounds/spike_be_20s.caf
    - Birdi/Resources/Sounds/spike_le_20s.caf
    - Birdi/Resources/Sounds/spike_be_45s.caf
    - Birdi/Resources/Sounds/spike_pcm_20s.wav
  modified:
    - scripts/generate_tones.py
    - scripts/check_sounds.py
    - scripts/test_generate_tones.py
    - scripts/test_check_sounds.py
    - Birdi/Resources/Sounds/sounds.json

key-decisions:
  - "Lab alarm IDs are registered before they are scheduled and removed on failure, so a resync triggered by AlarmKit's own change notification mid-probe never sees an unlisted live alarm"
  - "The limit probe report counts alarms the lab already held as lab alarms, so the total in 'N lab alarms with M Birdi alarms (T total)' is the true number AlarmKit held when it refused; the return value is only the probe alarms accepted"
  - "The lab asks for AlarmKit permission itself when it has not been asked, and logs and schedules nothing when it is denied"
  - "generate_tones.py --spike takes no other options and fails with exit 2 if any is given, instead of silently ignoring them"
  - "The AAC file is resampled by hand rather than with AVAudioConverter, to keep an escaping converter callback out of Swift 6 strict concurrency"

patterns-established:
  - "Lab test rig: SchedulerHarness plus a LabRegistry on the same throwaway defaults, orphanExclusions set the way plan 01-13 will set it, and a temporary Library directory removed in a teardown block"

requirements-completed: []

coverage:
  - id: D1
    description: "The lab schedules a test alarm one minute out titled Lab: <variant> under its own registry, logs the scheduled time to the second, and never writes the occurrence store"
    requirement: FND-07
    verification:
      - kind: unit
        ref: "BirdiTests/AlarmKitLabTests.swift#testTracerScheduleTestAddsOneLabAlarmAndOneRegistryEntryAndLeavesTheStoreAlone (macOS CI run 50350147790, again in 50351842795)"
        status: pass
    human_judgment: false
  - id: D2
    description: "With orphanExclusions returning the registry IDs a resync keeps lab alarms; without it the same resync cancels them"
    requirement: FND-07
    verification:
      - kind: unit
        ref: "AlarmKitLabTests.swift#testResyncKeepsTheLabAlarmWhenOrphanExclusionsReturnsTheRegistry, #testWithoutTheExclusionResyncWouldCancelTheLabAlarm (run 50350147790)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Cancel all lab alarms and the limit probe cancel only lab IDs; real alarms and the occurrence store are unchanged; the probe reports 54 with limit 64 and 10 real alarms and leaves nothing behind"
    requirement: FND-07
    verification:
      - kind: unit
        ref: "AlarmKitLabTests.swift#testCancelAllLabAlarmsRemovesEveryLabAlarmAndLeavesRealAlarmsAndTheStoreUnchanged, #testProbeLimitCountsHowManyMoreAlarmsFitThenCancelsEveryProbeAlarm, #testProbeLimitStopsAtMaxProbeWhenNothingRefuses (run 50350147790)"
        status: pass
    human_judgment: false
  - id: D4
    description: "The registry survives a relaunch, reads corrupt data as empty and uses its own key; the report has device model, iOS version and every log line; burst, observation, permission and failure paths behave"
    requirement: FND-07
    verification:
      - kind: unit
        ref: "AlarmKitLabTests.swift (17 tests in run 50350147790, 18 with the bundle test in run 50351842795)"
        status: pass
    human_judgment: false
  - id: D5
    description: "prepareLibrarySounds copies the bundled little-endian CAF into Library/Sounds and encodes an AAC .m4a of about 20 s from crisp_chime on the simulator"
    requirement: FND-07
    verification:
      - kind: unit
        ref: "AlarmKitLabTests.swift#testPrepareLibrarySoundsEncodesAnAACCopyOfTheChimeAndCopiesTheLittleEndianFileWhenBundled (run 50351842795)"
        status: pass
    human_judgment: false
  - id: D6
    description: "The four spike variants are generated reproducibly, bracket the 30 s cap (20 s and 45 s), cover big-endian CAF, little-endian CAF and PCM WAV, are listed as kind spike with CC0-1.0, and the checker accepts .wav only for spike"
    requirement: FND-07
    verification:
      - kind: unit
        ref: "scripts/test_generate_tones.py#SpikeVariantTests and scripts/test_check_sounds.py (56 Python tests, local); AlarmKitLabTests.swift#testTheFourSpikeFilesAreListedInTheManifestAndShipInTheAppBundle (run 50351842795)"
        status: pass
    human_judgment: false
  - id: D7
    description: "What AlarmKit actually does with each variant on a phone: which formats and spellings play, where playback is cut off or loops, whether Library/Sounds is searched, the real limit, and how late alarms ring"
    requirement: FND-07
    verification: []
    human_judgment: true
    rationale: "Everything above runs against FakeAlarmEngine. Nothing in this plan touched real AlarmKit; the measurements are the device session in plan 01-16."
  - id: D8
    description: "The lab screen is laid out, readable and usable: buttons are separately tappable inside list rows, the log scrolls and can be selected, Copy report puts the report on the pasteboard"
    requirement: FND-07
    verification: []
    human_judgment: true
    rationale: "CI compiled AlarmKitLabView and nothing rendered or tapped it. It also has no entry point until plan 01-13 adds the Settings row."

duration: about 21 min wall clock (two macOS CI runs of about 9 and 10 min)
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 15: AlarmKit Lab and Spike Sound Variants Summary

**An AlarmKit Lab that schedules per-variant test alarms, a 5-alarm burst, a limit probe, live lateness logging and a copyable report, all under its own alarm-ID registry so real alarms and the occurrence store are never touched, plus four bundled spike sounds (big-endian and little-endian CAF at 20 s, big-endian CAF at 45 s, PCM WAV at 20 s) generated reproducibly and listed in the manifest, with 18 new app tests green in macOS CI.**

## Performance

- **Duration:** about 21 min wall clock (about 17:28 to 17:49 UTC), mostly two macOS CI waits
- **Tasks:** 2 (1 tracer, 1 TDD)
- **Files:** 8 created, 5 modified (13 in the plan's list; nothing outside it)
- **CI:** tracer green on run 50350147790 (first attempt, 101 app tests); Task 2 green on run 50351842795 (first attempt, 102 app tests)
- **Local:** 56 Python tests pass, `python3 scripts/check_sounds.py` prints `sounds.json OK: 8 sounds`, `bash scripts/check_guards.sh` prints `guards OK`

## Accomplishments

- `LabRegistry` stores a JSON array of `LabEntry` under `birdi.lab.alarmIDs.v1`. `ids`, `all()`, `add` (same ID replaces), `remove` and `clear` work as the interface lists; unreadable data reads as empty.
- `AlarmKitLab` builds its variants from the catalog: every kind spike entry, the shipping `crisp_chime` with and without its extension, `lab_libsounds.caf`, `lab_aac.m4a` and the system default. `scheduleTest` schedules `Lab: <title>` one minute out and logs the fire time to the second. `scheduleBurst` schedules five crisp_chime alarms 2, 4, 6, 8 and 10 minutes out. `probeLimit` schedules probe alarms a year out until `.maximumLimitReached`, cancels every probe it made and logs `Limit reached after N lab alarms with M Birdi alarms scheduled (T total)`. `cancelAllLabAlarms` cancels registry IDs only. `pollLive` logs the first time each lab alarm is seen alerting, with lateness in seconds. `reportText` starts with the device model and iOS version and then the whole log.
- `prepareLibrarySounds` creates `Library/Sounds`, copies the bundled little-endian CAF to `lab_libsounds.caf`, and writes `lab_aac.m4a` from the bundled crisp_chime with `AVAudioFile` and AAC settings at 44.1 kHz mono.
- `AlarmKitLabView` has the sections Sound variants, Timing, Limit, Library/Sounds and Log, a Copy report button and a destructive Cancel all lab alarms button, and a `.task` loop that calls `pollLive()` every second while the screen is open.
- `generate_tones.py --spike` writes the four variants; running it twice gives identical bytes, and `spike_be_20s.caf` is byte-identical to `crisp_chime.caf`, so the variants differ only in format and length.
- `sounds.json` lists the four as kind spike with author "Birdi project (generated)", source "generated:scripts/generate_tones.py" and license CC0-1.0. `check_sounds.py` allows `.wav` only for kind spike and still says ".caf or .m4a" for any other kind.

## Task Commits

1. **Task 1 (tracer): lab schedules a test alarm under its own registry without touching real alarms**
   - `aa3a8c3` feat (registry, lab model, view, 17 tests)
2. **Task 2 (TDD): bundled spike sound variants in the manifest**
   - `8847c04` feat (generator flag, four audio files, manifest, checker rule, Python tests, bundle test)

**Plan metadata:** the `docs(01-15)` commit that follows this file.

## Decisions Made

- **Register first, schedule second.** A lab alarm ID is in the registry before `engine.schedule` runs and is removed again if scheduling fails. AlarmKit's own change notification triggers a resync about a second later, and the probe schedules dozens of alarms, so registering after would leave a window where the scheduler sees live alarms it does not own.
- **Probe numbers count everything the lab holds.** If lab alarms were already scheduled when the probe starts, the log's "lab alarms" figure includes them, so "T total" is what AlarmKit really held when it refused. The method still returns only the number of probe alarms accepted. With no earlier lab alarms (the case in the plan's example) the two figures are the same.
- **The lab asks for permission itself** if AlarmKit has not been asked, and records a denial in the log instead of failing quietly.
- **`--spike` refuses other options.** Mixing it with `--only`, `--duration`, `--allow-long` or `--endianness` exits with code 2 and writes nothing, so a typo cannot produce a file that looks like a spike variant but is not.
- **Hand-written resampling for the AAC file.** The bundled chime is 22.05 kHz; the lab encodes at 44.1 kHz as the plan says. A linear interpolation over the whole decoded buffer avoids `AVAudioConverter`'s escaping input block, which I could not compile locally and which risks Swift 6 sending errors like the ones in plan 01-09.

## Deviations from Plan

### Auto-fixed Issues

None needed fixing: both CI runs were green on the first attempt.

### Other departures from the plan text

- **[Rule 2 - Missing critical functionality] Permission handling in the lab.** The plan does not say what the lab does when AlarmKit permission is undetermined or denied. `ensureAuthorized()` requests it once and logs a denial. Test: `testPermissionIsRequestedOnceAndADeniedAnswerSchedulesNothing`.
- **[Rule 2 - Missing critical functionality] A failed schedule leaves no registry entry.** The registry is written before scheduling (see Decisions), so the failure path removes it. Test: `testAScheduleFailureLeavesNoRegistryEntryBehind`.
- **A warning in the log** when a `lab_` variant is rung before `prepareLibrarySounds` has put its file in Library/Sounds, so a silent fallback to the default sound is not mistaken for a result.
- **`AlarmKitLab.init` has two extra defaulted parameters**, `bundle` and `libraryDirectory`, so the Library/Sounds test writes to a temporary directory. The signature in the plan still works unchanged.
- **Additions to the interface:** `probeSummary`, `isProbing`, `LabRegistry.defaultKey`, `AlarmKitLab.clockString(_:timeZone:)`, `AlarmKitLab.writeAAC(from:to:)`, and `libraryCAFName` and `libraryAACName` constants.
- **`check_sounds.py` hint for a tone with a .wav file** reads "must end in .caf or .m4a (.wav is allowed only for kind spike)". It still contains ".caf or .m4a", so the existing test passes unchanged.
- **An extra bundle test**, `testTheFourSpikeFilesAreListedInTheManifestAndShipInTheAppBundle`, lives in `AlarmKitLabTests.swift` because that file is in this plan's list and `AppBundleTests.swift` is not. It also checks that the manifest still has exactly four kind tone entries.
- **TDD for Task 2:** tests and implementation went into one commit. I ran the new Python tests against the old scripts first in a scratch copy and they failed as expected (6 failures, 4 errors), then passed against the new ones. Task 1 is a tracer, with tests and code in one commit as in plans 01-09 and 01-12.
- **`test_generate_tones.py` was edited in two existing tests**: `test_manifest_lists_exactly_the_generated_tones` now looks only at kind tone entries, and `test_committed_manifest_passes_the_checker` expects 8 sounds. Both are direct consequences of adding four manifest entries.

**Total deviations:** 0 auto-fixed bugs, 2 missing-critical additions, plus the departures above.
**Impact:** none on plan 01-13 or 01-16; the interface in the plan is intact and only grew.

## Authentication Gates

None.

## Issues Encountered

None. `scripts/ci-verify.sh` ran in snapshot mode only (nothing pushed to `main`) and `git ls-remote origin 'refs/heads/ci/*'` is empty afterwards. `tmp-images/` and `.planning/state.json` were not touched, and no app icon or mascot art changed.

## Known Stubs

None. The lab screen text is real instruction copy, not placeholder.

## Threat Flags

| Flag | File | Description |
|------|------|-------------|
| threat_flag: file-write | Birdi/Diagnostics/AlarmKitLab.swift | `prepareLibrarySounds` writes two files into the app's own `Library/Sounds` folder. It writes only fixed file names inside the app container and reads only bundled files. The lab has no entry point yet, so this cannot run until plan 01-13 adds the Settings row. |

T-01-28 is mitigated and tested: the registry is separate, the probe cancels only the IDs it created, cancel-all touches registry IDs only, and the tests assert the real alarm set and the occurrence store are unchanged. T-01-29 is mitigated and tested: `orphanExclusions` returning the registry keeps lab alarms through a resync, and lab IDs are never written to the store. T-01-SC: no package installs; tone generation uses the Python standard library.

## Not Verified

- **Nothing here has touched real AlarmKit.** Every Swift test uses `FakeAlarmEngine`. Whether AlarmKit accepts an alarm a year out, what `.maximumLimitReached` actually looks like on a phone, whether `AlarmManager.shared.alarms` reports `.alerting` while the lab screen is open, and which sound spellings and formats play are exactly what plan 01-16 measures.
- **The `.fixed(Date)` alarm a year away** used by the probe is a guess. If AlarmKit refuses far-future dates for some other reason, the probe stops on an `other` error and the log says so, so the limit number would not be a real limit. Check the log line before trusting the figure.
- **The probe shares the real alarm budget while it runs.** A resync during the probe can briefly see the limit and record `lastIssue = .limitReached`; the scheduler reschedules what it missed after the probe alarms are cancelled. This was reasoned, not run.
- **Lateness is only measured while the lab screen is open and in front**, at about one second resolution. An alarm that rings while the app is in the background or the phone is locked is first seen when the screen comes back, so its lateness reads too large. The view footer says to keep the screen open.
- **AAC encoding was only run on the CI simulator.** It produced a file of about 20 s there; encoding on a real device uses the same API but was not run.
- **The 45 s file and the PCM WAV have never been played by anything.** CI checks their bytes and manifest entries, not their sound.
- **`AlarmKitLabView` was compiled but never rendered or tapped.** It has no entry point yet.
- **`scheduler.orphanExclusions` is not wired in `AppServices` and the lab is not constructed anywhere in the app.** The plan leaves both to plan 01-13. Until then no lab code runs in the real app.
- `swift-test-core.sh` was not run: no BirdiCore code changed. Nothing app-side was built or run locally (Linux, no Xcode).

## User Setup Required

None.

## Next Phase Readiness

- **Plan 01-13** needs to add a Settings row that opens `AlarmKitLabView`, build `AlarmKitLab(engine:registry:catalog:realScheduledCount:)` from `AppServices` (engine is `AlarmKitEngine`, registry is `LabRegistry(defaults: .standard)`, `realScheduledCount` is `{ scheduler.scheduledEntries().count }`), and set `scheduler.orphanExclusions = { registry.ids }` with the same registry. The lab test rig shows exactly that wiring. The lab and the scheduler's exclusion must read the same registry, meaning the same `UserDefaults`, or the scheduler will cancel lab alarms as orphans.
- **Plan 01-16** can ring each variant, run the burst and the probe, copy the report from the lab and record the results. FND-07 stays open until those measurements exist.

## Self-Check: PASSED

- All eight created files and five modified files exist; commits `aa3a8c3` and `8847c04` are ancestors of HEAD; `git rev-list --count f4b46f4..HEAD` gave 2 before this file.
- Acceptance greps: `birdi.lab.alarmIDs.v1` in LabRegistry 2, `func probeLimit` 1, `kAudioFormatMPEG4AAC` 1, `orphanExclusions` in AlarmKitLabTests 1, `Cancel all lab alarms` in the view 1, `"kind": "spike"` in sounds.json 4. The WAV one-liner (16-bit, 20 s) exits 0. `python3 scripts/check_sounds.py` prints `sounds.json OK: 8 sounds`.
- Plan verification: `python3 -m unittest discover -s scripts -p 'test_*.py'` ran 56 tests, OK; `bash scripts/check_guards.sh` prints `guards OK`; `bash scripts/ci-verify.sh ci-macos.yml` ended `ci-verify: ci-macos.yml success run 50351842795` on the final code, with 102 app tests and no failures.

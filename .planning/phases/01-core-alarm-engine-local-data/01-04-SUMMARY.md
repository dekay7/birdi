---
phase: 01-core-alarm-engine-local-data
plan: 04
subsystem: data-contracts
tags: [swift, swift-testing, foundation, codable, validation, sound-catalog, linux, podman]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "AlarmSpec, WakeUpCheckTiming.normalizedDelay, desiredOccurrences (plan 01-01)"
provides:
  - "ChallengeType, SunriseConfig, AudioConfig, HeavySleeperConfig with tolerant decodeIfPresent decoders"
  - "AlarmDraft with D-05 newAlarm(), validated(), spec(id:skippedOccurrence:), repeatSummary, displayLabel"
  - "SoundCatalog, SoundEntry, SoundKind with manifest-driven alarmToneFileName(for:)"
  - "PreAlarmLoop with the six locked DEC-05 ids and title(for:)"
affects: [01-07, 01-09, 01-12, 01-13, 01-14]

estimate:
  tokens: 45000
actuals:
  tokens: 9980
  tasks: 2
  commits: 4
plan_head_before: c09289c911e19c1711240f78b93f82ccd9450274
plan_head_after: 52840572c4b9cb9e28228572df277bcc0b29b8a2

tech-stack:
  added: []
  patterns:
    - "Every embedded config decodes with decodeIfPresent and falls back to the property default, so `{}` is a valid stored value"
    - "Editor edits an AlarmDraft and saves draft.validated(); validation is idempotent"
    - "Tone file names are resolved from sounds.json at schedule time; a nil result means use the default sound"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/Configs.swift
    - Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift
    - Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ConfigsTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift
  modified: []

key-decisions:
  - "AudioConfig has a hand-written encode(to:) that writes an explicit null for a nil preAlarmSoundID; the synthesized encoder omits the key and the tolerant decoder would then read it back as gentle_birds"
  - "ChallengeType decodes any non-string or unrecognized value as .shake, not only unknown strings"
  - "SoundCatalog drops an entry with an unknown kind or a missing id, file, kind or title instead of failing the manifest; author, sourceURL and license default to empty"
  - "alarmToneFileName also returns nil for a file name containing a slash, so the manifest can only name a bundled file"

patterns-established:
  - "Absent key means default, explicit null means nil, for optional config fields"

requirements-completed: [DATA-03, EDIT-01, EDIT-02, FND-04]

coverage:
  - id: D1
    description: "Configs decode `{}` to defaults, ignore unknown keys, map unknown ChallengeType to .shake, and keep absent versus null preAlarmSoundID distinct"
    requirement: DATA-03
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ConfigsTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "AlarmDraft.newAlarm matches D-05, D-07 and D-08 and flows through validated() and spec() into desiredOccurrences (10 primaries, 07:00, Monday to Friday)"
    requirement: EDIT-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift#newAlarmFlowsIntoDesiredOccurrences"
        status: pass
    human_judgment: false
  - id: D3
    description: "validated() clamps hour, minute, days, sunrise duration, volume (0.05 steps), delay, label (60 Characters) and is idempotent"
    requirement: EDIT-02
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "SoundCatalog decodes sounds.json, resolves tone file names from the manifest, returns nil for unknown or non-tone ids, and PreAlarmLoop lists the six DEC-05 ids"
    requirement: FND-04
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift"
        status: pass
    human_judgment: false

duration: 3min
completed: 2026-12-18
status: complete
---

# Phase 01 Plan 04: Config Structs, AlarmDraft and Sound Catalog Summary

**Tolerant Codable configs (decodeIfPresent, `{}` gives defaults), a validated AlarmDraft with D-05 defaults that feeds the scheduling engine, and a manifest-driven SoundCatalog, all Foundation-only and covered by 54 new Swift Testing tests on Linux**

## Performance

- **Duration:** 3 min
- **Started:** 2026-12-18T06:50:40Z
- **Completed:** 2026-12-18T06:54:00Z
- **Tasks:** 2
- **Files modified:** 6 (all created)

## Accomplishments
- `ChallengeType`, `SunriseConfig`, `AudioConfig` and `HeavySleeperConfig` match the blueprint section 4 fields and defaults. Every decoder uses `decodeIfPresent`, so stored alarms survive added fields and stray unknown keys.
- `AlarmDraft.newAlarm()` returns the D-05 draft (7:00 AM, Monday to Friday, sunrise on for 20 minutes, `crisp_chime`, Wake-Up Check off with a 5-minute delay). The tracer test feeds it through `validated()` and `spec()` into `desiredOccurrences` and gets 10 primaries at 07:00 on weekdays.
- `validated()` clamps hour and minute, dedupes and sorts repeat days, snaps sunrise duration to 10, 15, 20 or 30, snaps volume to 0.05 steps, normalizes the check delay and caps labels at 60 whole Characters (emoji, combining accents and ZWJ sequences are never split). It is idempotent.
- `SoundCatalog.decode` reads the sounds.json schema; `alarmToneFileName(for:)` returns the manifest file for tone and spike entries and nil otherwise. A test asserts every tone entry resolves through it.
- `bash scripts/swift-test-core.sh`: 137 tests in 12 suites pass (42 from 01-01, the rest from 01-03 and this plan).

## Task Commits

1. **Task 1 (tracer): tolerant configs and the new-alarm draft**
   - RED `7e1bee0` (test): build failed because the types did not exist
   - GREEN `347fbd3` (feat)
2. **Task 2: sound catalog and pre-alarm loop catalog**
   - RED `a7aff2c` (test): build failed because SoundCatalog did not exist
   - GREEN `5284057` (feat)

**Plan metadata:** committed separately as `docs(01-04): complete config structs, alarm draft and sound catalog plan`.

## Files Created/Modified
- `Packages/BirdiCore/Sources/BirdiCore/Configs.swift` - four config types with tolerant decoders
- `Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift` - draft, defaults, validation, spec mapping, summaries
- `Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift` - SoundKind, SoundEntry, SoundCatalog, PreAlarmLoop
- `Packages/BirdiCore/Tests/BirdiCoreTests/ConfigsTests.swift` - 18 tests
- `Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift` - 23 tests
- `Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift` - 13 tests

## Decisions Made
- See `key-decisions` above. The explicit-null encoder for `AudioConfig` is the one that matters for later plans: SwiftData stores the config as JSON, so without it, choosing "no pre-alarm sound" would revert to `gentle_birds` after the next save and load.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Synthesized encoder loses a nil preAlarmSoundID**
- **Found during:** Task 1 (designing the absent-versus-null decoder)
- **Issue:** The plan says to use the synthesized `encode(to:)`. For `String?` the synthesized encoder omits the key when the value is nil, and the plan's own decoder reads an absent key as "gentle_birds". A user's "no pre-alarm sound" choice would silently flip back after a round trip.
- **Fix:** Hand-written `AudioConfig.encode(to:)` that writes the explicit null. Test `nilPreAlarmSoundSurvivesARoundTrip` covers it.
- **Files modified:** `Packages/BirdiCore/Sources/BirdiCore/Configs.swift`
- **Commit:** `347fbd3`

**2. [Rule 2 - Missing critical functionality] Tolerance beyond the plan**
- **Found during:** Tasks 1 and 2 (threat register T-01-05, T-01-30)
- **Issue:** The plan only required unknown ChallengeType strings to map to `.shake`. A non-string value would still throw and discard a stored alarm. A NaN volume would pass through `validated()`. A manifest file name with a path component would be handed to AlarmKit.
- **Fix:** `ChallengeType.init(from:)` maps any undecodable value to `.shake`; `validated()` turns a NaN volume into 0; `alarmToneFileName` returns nil for names containing `/`. Each has a test.
- **Files modified:** `Configs.swift`, `AlarmDraft.swift`, `SoundCatalog.swift`
- **Commits:** `347fbd3`, `5284057`

**Total deviations:** 2 auto-fixed (1 bug, 1 missing critical). **Impact:** none on the plan's contracts; both are additive hardening.

## Issues Encountered
None.

## Known Stubs
None.

## Threat Flags
None. T-01-05 and T-01-30 are mitigated and tested. T-01-SC: no package installs.

## User Setup Required
None - no external service configuration required.

## Next Phase Readiness
- Plans 01-07, 01-09, 01-12, 01-13 and 01-14 can consume `AlarmDraft`, the config structs and `SoundCatalog` from BirdiCore.
- Not verified here: macOS or Xcode builds and SwiftData storage of these structs. The shared package manifest builds on Linux only; plan 01-06 runs the suite on macOS.
- `PreAlarmLoop` lists ids only; the loop audio files arrive in Phase 2.

## Self-Check: PASSED

All six created files exist; commits `7e1bee0`, `347fbd3`, `a7aff2c` and `5284057` are ancestors of HEAD; `bash scripts/swift-test-core.sh` passes with 137 tests; `import Foundation` is the only import in `Packages/BirdiCore/Sources`.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

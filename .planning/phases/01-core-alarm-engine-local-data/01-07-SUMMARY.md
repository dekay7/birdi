---
phase: 01-core-alarm-engine-local-data
plan: 07
subsystem: data-models
tags: [swiftdata, versioned-schema, cloudkit-safe, json-blob, swift-testing, macos-ci]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "AlarmDraft, config structs with tolerant decoders, AlarmSpec, OccurrenceRef (01-01, 01-04); BirdiShared package and macOS CI (01-06)"
provides:
  - "BirdiSchemaV1 (VersionedSchema 1.0.0) with nested WakeAlarm and WakeRecord, module typealiases, BirdiMigrationPlan (no stages)"
  - "BirdiModelContainer.make(inMemory:) with cloudKitDatabase .none"
  - "WakeAlarm.draft, apply(_:), spec, init(draft:); WakeRecord.matching, sortedHistory, occurrenceRef"
  - "LightControlService and WeatherProvider protocols with NoOp implementations and WeatherSnapshot"
affects: [01-09, 01-11, 01-12, 01-13, 01-14]

estimate:
  tokens: 45000
actuals:
  tokens: 6480
  tasks: 3
  commits: 3
plan_head_before: ce96edae5e9808d025d669f0386d08b2002aab30
plan_head_after: 8e3f25ce10122a027f2bd0ba68324f1323807e36

tech-stack:
  added: []
  patterns:
    - "Configs stored as JSON Data blobs with computed typed accessors; empty or corrupt data reads as the default config"
    - "Encoder uses .sortedKeys so equal configs produce equal bytes"
    - "Upsert by fetching WakeRecord.matching(alarmID:scheduledTime:) because the store never merges rows"
    - "Unknown stored challenge raw value reads as .shake, same rule as the Codable decoder"

key-files:
  created:
    - Packages/BirdiShared/Sources/BirdiShared/Models/BirdiSchemaV1.swift
    - Packages/BirdiShared/Sources/BirdiShared/Models/WakeAlarm+Mapping.swift
    - Packages/BirdiShared/Sources/BirdiShared/Models/BirdiModelContainer.swift
    - Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift
    - Packages/BirdiShared/Sources/BirdiShared/Services/WeatherProvider.swift
    - Packages/BirdiShared/Tests/BirdiSharedTests/ModelTests.swift
    - Packages/BirdiShared/Tests/BirdiSharedTests/ServiceStubTests.swift
  modified: []

key-decisions:
  - "Config storage format is json-blob (user decision, Task 1 checkpoint): sunriseData, audioData, heavySleeperData as Data with typed accessors, and challengeCompletedRaw as String? on WakeRecord. Adding a config field never needs a schema migration; config fields cannot be used in SwiftData predicates (Birdi never queries by them)."
  - "A stored challenge raw value this build does not recognise reads as .shake, not nil, so it stays consistent with ChallengeType's decoder and a completed challenge is never reported as absent"
  - "WakeRecord.matching returns every match rather than fetchLimit 1, so callers can detect and repair duplicates"
  - "Test suite is .serialized so each test's in-memory container is the only one alive"

patterns-established:
  - "Fixed epoch defaults (Date(timeIntervalSince1970: 0)) for Date properties so launch time never enters the schema"
  - "Doc comments must not contain the uniqueness-attribute spellings, because check_guards.sh greps comments too"

requirements-completed: [DATA-01, DATA-02, DATA-04, DATA-05]

coverage:
  - id: D1
    description: "WakeAlarm is a CloudKit-safe SwiftData model with a default on every stored property, no uniqueness attribute and no relationships; identical alarms with different ids stay two rows and WakeAlarm() reads back with every blueprint default"
    requirement: DATA-01
    verification:
      - kind: test
        ref: "Packages/BirdiShared/Tests/BirdiSharedTests/ModelTests.swift#identicalAlarmsStayTwoRows, #defaultAlarmReadsBackWithDefaults, #nonDefaultAlarmRoundTrip (macOS CI run 50267624313)"
        status: pass
      - kind: other
        ref: "bash scripts/check_guards.sh -> guards OK (guard 4, no uniqueness attribute in BirdiShared)"
        status: pass
    human_judgment: false
  - id: D2
    description: "WakeRecord is a SwiftData model with defaults on every property; same-alarm same-time records are never merged, matching() finds them, nil wakeUpCheckPassed and nil challengeCompleted stay distinct from false, sortedHistory is deterministic"
    requirement: DATA-02
    verification:
      - kind: test
        ref: "Packages/BirdiShared/Tests/BirdiSharedTests/ModelTests.swift#recordsAreNotMerged, #triStateStaysDistinct, #sortedHistoryOrder (macOS CI run 50267624313)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Models live in BirdiSchemaV1 (1.0.0) and the container is built with BirdiMigrationPlan and cloudKitDatabase .none"
    requirement: DATA-04
    verification:
      - kind: test
        ref: "ModelTests.swift#schemaVersion plus every container-backed test building through BirdiModelContainer.make (macOS CI run 50267624313)"
        status: pass
      - kind: other
        ref: "grep -c 'cloudKitDatabase: .none' BirdiModelContainer.swift -> 1"
        status: pass
    human_judgment: false
  - id: D4
    description: "Config blobs that are empty, garbage, truncated JSON or missing fields read back as defaults and never crash; WakeAlarm maps to and from AlarmDraft and to AlarmSpec without losing a field"
    requirement: DATA-01
    verification:
      - kind: test
        ref: "ModelTests.swift#garbageBlobReadsAsDefault, #emptyBlobReadsAsDefault, #partialBlobUsesTolerantDecoder, #applyValidates, #applyKeepsSkippedOccurrence, #specMapping (macOS CI run 50267624313)"
        status: pass
    human_judgment: false
  - id: D5
    description: "LightControlService and WeatherProvider protocols live in BirdiShared with NoOp implementations, no HomeKit or WeatherKit imports"
    requirement: DATA-05
    verification:
      - kind: test
        ref: "Packages/BirdiShared/Tests/BirdiSharedTests/ServiceStubTests.swift (4 tests, macOS CI run 50324906616)"
        status: pass
      - kind: other
        ref: "grep -rlE '^import (HomeKit|WeatherKit)' Packages/BirdiShared/Sources -> empty"
        status: pass
    human_judgment: false
  - id: D6
    description: "Behavior on a real device store (on-disk SwiftData file, an actual upgrade from V1 to a later schema, CloudKit staying off with an iCloud entitlement present)"
    verification: []
    human_judgment: true
    rationale: "CI only exercises in-memory containers on the simulator. No V2 schema exists yet, so no migration was run, and no on-disk or entitlement scenario was tested."

duration: about 35 min of active work (two macOS CI waits of about 7 and 9 min); wall clock was longer because the session sat idle after the first CI run
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 07: Versioned SwiftData Models and Service Seams Summary

**BirdiSchemaV1 with WakeAlarm and WakeRecord stored with JSON-blob configs (user-approved json-blob), a CloudKit-off versioned container, draft and spec mapping, and no-op light and weather service seams, all green in macOS CI.**

## Performance

- **Duration:** about 35 min active (see frontmatter note)
- **Tasks:** 3 (1 decision checkpoint, 1 tracer, 1 TDD task)
- **Files created:** 7, none modified
- **CI:** Task 2 run 50267624313 green (ios job 7m23s); Task 3 run 50324906616 green

## Accomplishments

- `BirdiSchemaV1` (version 1.0.0) nests both `@Model` classes, with module-level typealiases `WakeAlarm` and `WakeRecord`, and `BirdiMigrationPlan` listing only V1 with no stages. `BirdiModelContainer.make(inMemory:)` builds the container with the migration plan and `cloudKitDatabase: .none` (T-01-12).
- `WakeAlarm` has a default on every stored property. `sunrise`, `audio` and `heavySleeper` are computed accessors over `sunriseData`, `audioData` and `heavySleeperData`; getters return the default config when the blob is empty or undecodable (T-01-11), and setters encode with sorted keys. A nil `preAlarmSoundID` survives the round trip because of the explicit-null encoder from plan 01-04.
- `WakeRecord` stores the challenge as `challengeCompletedRaw` with a typed `challengeCompleted` accessor, keeps `wakeUpCheckPassed` and `challengeCompleted` as true tri-state, and has `matching`, `sortedHistory` (scheduledTime descending, then id string ascending) and `occurrenceRef`.
- `WakeAlarm.draft`, `apply(_:)` (validates first, leaves `skippedOccurrence` alone), `spec` and `init(draft:)` round-trip every field; `ModelTests` compares a saved and re-fetched alarm to `AlarmDraft.newAlarm().validated()`.
- `LightControlService`, `WeatherProvider`, `WeatherSnapshot` and the two no-op types are pure Swift in BirdiShared with no framework imports.

## Task Commits

1. **Task 1: storage format decision** - no commit. Resolved by the user as `json-blob` (relayed by the orchestrator); the plan's json-blob branch was implemented.
2. **Task 2 (tracer): versioned models saved and read back in CI** - `451f11e` (feat). `scripts/check_guards.sh` printed `guards OK`; CI run 50267624313 green on the first attempt.
3. **Task 3 (TDD): service protocols and no-op implementations**
   - RED `a4aecec` (test)
   - GREEN `8e3f25c` (feat); CI run 50324906616 green

**Plan metadata:** the docs(01-07) commits that follow this file.

## Decisions Made

- **Config storage: json-blob** (user decision). Consequences recorded for later plans: config fields are not queryable with `#Predicate`; the Phase 4 `.birdi` export can reuse the same JSON shape; the Phase 5 CloudKit record shape is `Data` blobs plus scalars.
- Unknown stored challenge raw value reads as `.shake`, matching `ChallengeType.init(from:)`.
- `matching` has no fetch limit so duplicates are visible to callers.

## Deviations from Plan

None - plan executed exactly as written, with two process notes:

- **TDD RED not run in CI.** Task 3's tests were committed before the implementation, but the RED state was not executed: it would fail to compile by construction (the types did not exist) and a macOS run costs about 8 minutes. The GREEN run is the only CI evidence.
- **Local ci-verify wrapper timed out on Task 3.** The wrapper was started with `timeout 590` and the macOS run took longer, so the wrapper exited 124 before printing its final line. The temporary remote branch was cleaned up by its exit trap. The run itself finished and was confirmed with `gh run view 50324906616` (`conclusion: success`, status completed).

**Total deviations:** 0 auto-fixed.

## Authentication Gates

None.

## Issues Encountered

None. Both macOS runs were green without a fix iteration.

## Known Stubs

None. The no-op service types are intentional seams per DATA-05; Phase 5 supplies real implementations.

## Threat Flags

None. T-01-11 (garbage blob reads as default, tested) and T-01-12 (`cloudKitDatabase: .none`) are mitigated. T-01-SC: no package installs.

## Not verified

- Nothing was built or run locally (Linux, no Swift or Xcode). All compilation and tests ran only in GitHub Actions on the iOS simulator. I did not read the per-test pass list from the CI log; the zero-test guard and a green BirdiShared step are the evidence that the new tests ran and passed.
- Only in-memory containers were exercised. An on-disk store, an actual V1 to V2 migration (no V2 exists), and CloudKit staying off with an iCloud entitlement present are untested.
- `#Predicate` on a type reached through a typealias into a nested `@Model` class compiled and passed in CI (`recordsAreNotMerged`), but behavior on older OS versions was not checked.

## Next Phase Readiness

- Plans 01-09, 01-11, 01-12, 01-13 and 01-14 can use `WakeAlarm`, `WakeRecord`, `BirdiModelContainer.make`, the mapping helpers and the service protocols from BirdiShared.
- Callers that record wakes must upsert through `WakeRecord.matching`, not rely on the store to dedupe.
- Callers that clear `skippedOccurrence` own that rule; `apply(_:)` never touches it.

## Self-Check: PASSED

All seven created files exist; commits `451f11e`, `a4aecec` and `8e3f25c` are ancestors of HEAD; `git rev-list --count ce96eda..HEAD` gives 3; `bash scripts/check_guards.sh` prints `guards OK`; acceptance greps all at least 1 and the HomeKit/WeatherKit import grep is empty; macOS CI runs 50267624313 and 50324906616 concluded success.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

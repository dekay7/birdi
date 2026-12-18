---
phase: 01-core-alarm-engine-local-data
plan: 01
subsystem: scheduling
tags: [swift, swift-testing, foundation, calendar, dst, linux, podman]

requires: []
provides:
  - "BirdiCore Swift package (tools 6.2, Foundation only) tested on Linux"
  - "nextFireDate, windowEnd, primaryOccurrences with DST-correct Calendar math"
  - "wakeUpCheckTimes and WakeUpCheckTiming (delays 3, 5, 10, 15)"
  - "desiredOccurrences (skip, handled exclusions, 64 and 32 caps, stable order) and resyncPlan"
  - "scripts/swift-test-core.sh Linux test runner"
affects: [01-03, 01-04, 01-09, 01-11, 01-12]

estimate:
  tokens: 45000
actuals:
  tokens: 10540
  tasks: 2
  commits: 2
plan_head_before: 0ff33920bf97dec747f4be2c931436f484150d09
plan_head_after: 91beeb4fc647e9934e77903b7b4e7b7999f8ab30

tech-stack:
  added: [Swift Testing, swift:6.2 container via podman]
  patterns:
    - "Pure functions take now and calendar as inputs; nothing reads Date() or TimeZone.current"
    - "Resync key is (alarmID, fireDate, kind), never the AlarmKit ID"
    - "Window end stepped with Calendar, never by adding seconds"

key-files:
  created:
    - Packages/BirdiCore/Package.swift
    - Packages/BirdiCore/Sources/BirdiCore/AlarmSpec.swift
    - Packages/BirdiCore/Sources/BirdiCore/Occurrence.swift
    - Packages/BirdiCore/Sources/BirdiCore/OccurrenceCalculator.swift
    - Packages/BirdiCore/Sources/BirdiCore/WakeUpCheckTiming.swift
    - Packages/BirdiCore/Sources/BirdiCore/Resync.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/OccurrenceTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ResyncTests.swift
    - scripts/swift-test-core.sh
  modified: []

key-decisions:
  - "The 64 cap counts primaries and Wake-Up Checks together and primaries win; checks fill only the remaining slots, up to maxWakeUpChecks (32)"
  - "Early-dismissed primaries use no cap slots; their checks are eligible only within the range of kept primaries"
  - "A repeating spec whose repeatDays are all out of range yields no occurrences rather than becoming one-time"
  - "resyncPlan sorts by fireDate, alarmID, kind, then alarmKitID so duplicates stay deterministic"

patterns-established:
  - "Linux test gate: scripts/swift-test-core.sh fails on non-zero exit or when no 'Test run with N tests ... passed' line appears"

requirements-completed: [FND-02, SCHED-01, SCHED-02, SCHED-03, SCHED-06, CHK-02]

coverage:
  - id: D1
    description: "BirdiCore is Foundation-only and its suite passes on Linux via scripts/swift-test-core.sh"
    requirement: FND-02
    verification:
      - kind: command
        ref: "bash scripts/swift-test-core.sh"
        status: pass
    human_judgment: false
  - id: D2
    description: "DST-correct occurrences: spring forward, fall back once, Sydney, Kolkata, weekday masks, one-time, window boundary, time zone change, input clamping"
    requirement: SCHED-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/OccurrenceTests.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "14-day rolling window with caps, skip and handled exclusions, stable ordering"
    requirement: SCHED-02
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ResyncTests.swift#DesiredOccurrencesTests"
        status: pass
    human_judgment: false
  - id: D4
    description: "Pure resync diff keyed on (alarmID, fireDate, kind), including time zone change re-keying"
    requirement: SCHED-03
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ResyncTests.swift#ResyncPlanTests"
        status: pass
    human_judgment: false
  - id: D5
    description: "ScheduledOccurrence JSON round trip"
    requirement: SCHED-06
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ResyncTests.swift#ScheduledOccurrenceCodingTests"
        status: pass
    human_judgment: false
  - id: D6
    description: "Wake-Up Check timing (T+delay, alarm 30 s later) and delay normalization"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ResyncTests.swift#WakeUpCheckTimingTests"
        status: pass
    human_judgment: false

duration: 5min
completed: 2026-12-18
status: complete
---

# Phase 01 Plan 01: BirdiCore Scheduling Engine Summary

**Foundation-only BirdiCore package with DST-correct Calendar.nextDate occurrences, a 14-day capped rolling window, Wake-Up Check timing and a pure (alarmID, fireDate, kind) resync diff, proven by 42 Swift Testing tests on Linux**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-18T06:35:23Z
- **Completed:** 2026-12-18T06:40:10Z
- **Tasks:** 2
- **Files modified:** 9 (all created)

## Accomplishments
- BirdiCore package (swift-tools-version 6.2, Foundation only) with the AlarmSpec, Occurrence and WindowPolicy contracts that later plans consume.
- DST behavior verified on Linux (Swift 6.2.4): 2:30 on 2026-03-08 in New York fires at 03:00 EDT; 1:30 on 2026-11-01 fires once, next on 2026-11-02 at 01:30 EST; Sydney, Kolkata, weekday masks and window boundaries covered.
- `desiredOccurrences` applies skip, early-dismissed and resolved-check exclusions, the 64 and 32 caps and a stable sort; `resyncPlan` turns a time zone change into one cancel plus one schedule per occurrence.
- `scripts/swift-test-core.sh` runs the suite natively or in the swift:6.2 podman image and cannot pass on an empty suite.

## Task Commits

1. **Task 1: Tracer, BirdiCore package with DST-correct occurrence window** - `e91f02d` (feat)
2. **Task 2: Wake-Up Check timing, capped desired set and resync diff** - `91beeb4` (feat)

**Plan metadata:** committed separately as `docs(01-01): complete BirdiCore scheduling engine plan`.

## Files Created/Modified
- `Packages/BirdiCore/Package.swift` - package manifest, tools 6.2, iOS/macOS/watchOS 26
- `Packages/BirdiCore/Sources/BirdiCore/AlarmSpec.swift` - alarm value snapshot
- `Packages/BirdiCore/Sources/BirdiCore/Occurrence.swift` - OccurrenceKind, OccurrenceRef, OccurrenceKey, Occurrence
- `Packages/BirdiCore/Sources/BirdiCore/OccurrenceCalculator.swift` - nextFireDate, windowEnd, primaryOccurrences, WindowPolicy
- `Packages/BirdiCore/Sources/BirdiCore/WakeUpCheckTiming.swift` - delay options and check times
- `Packages/BirdiCore/Sources/BirdiCore/Resync.swift` - HandledOccurrences, desiredOccurrences, ScheduledOccurrence, ResyncPlan, resyncPlan
- `Packages/BirdiCore/Tests/BirdiCoreTests/OccurrenceTests.swift` - 15 occurrence tests
- `Packages/BirdiCore/Tests/BirdiCoreTests/ResyncTests.swift` - 27 timing, desired-set, resync and coding tests
- `scripts/swift-test-core.sh` - Linux test runner

## Decisions Made
- The 64 cap is shared by primaries and checks and primaries win. With 10 daily alarms (140 candidates) the result is 64 primaries and 0 checks; with 3 daily alarms it is 42 primaries and 22 checks. Worth confirming that primaries should always beat checks.
- Early-dismissed primaries consume no cap slots; their checks are only eligible within the kept range.
- All-invalid repeat days yield no occurrences (not one-time).
- Extra deterministic tie-breaks in `resyncPlan` (kind, then alarmKitID).

## Deviations from Plan

None - plan executed exactly as written.

The branch was `master`, which the commit guard treats as protected, so commits were held until the user chose a phase branch (`gsd/phase-01`). No code changed because of it.

## Issues Encountered
- Commits were blocked on `master` until the coordinator relayed the user's choice of a phase branch. Resolved.

## Known Stubs
None.

## Threat Flags
None. T-01-01 is mitigated (hour and minute clamped, weekdays outside 1...7 dropped, tested). T-01-SC: no package installs.

## User Setup Required
None - no external service configuration required.

## Next Phase Readiness
- BirdiCore contracts are ready for plans 01-03, 01-04, 01-09 and 01-11.
- Not verified here: macOS or Xcode builds. Plan 01-06 runs the suite on the macOS runner to confirm Foundation parity.

## Self-Check: PASSED

All nine created files exist; commits `e91f02d` and `91beeb4` are ancestors of HEAD; `bash scripts/swift-test-core.sh` passes with 42 tests.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

---
phase: 01-core-alarm-engine-local-data
plan: 03
subsystem: scheduling
tags: [swift, swift-testing, foundation, skip-next, im-up, reconcile, linux, podman]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "AlarmSpec, Occurrence, primaryOccurrences, windowEnd, desiredOccurrences, HandledOccurrences, ScheduledOccurrence (plan 01-01)"
provides:
  - "skipNext, canSkipNext, undoSkip, clearingExpiredSkip, applyingEdit, settingEnabled"
  - "imUpWindowStart and isImUpAvailable (elapsed-time window, DST safe)"
  - "NextAlarmSummary and nextAlarmSummary for the Next Alarm card"
  - "LiveAlarmState, LiveAlarm, ReconcileResult and reconcile for live AlarmKit state"
affects: [01-09, 01-11, 01-13]

estimate:
  tokens: 50000
actuals:
  tokens: 8950
  tasks: 3
  commits: 6
plan_head_before: 8b647e0c438f0e470a31110bed9919799c01767c
plan_head_after: a77fe0de7b6e20940c18fc6579ddc108e9b17a3f

tech-stack:
  added: []
  patterns:
    - "Pure functions take now and calendar as inputs; nothing reads Date() or TimeZone.current"
    - "I'm Up window is an elapsed-time offset (addingTimeInterval), never Calendar arithmetic"
    - "reconcile returns a protected bucket that callers must never cancel; future is the only resyncPlan input"
    - "TDD per task: failing test commit, then implementation commit"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/AlarmActions.swift
    - Packages/BirdiCore/Sources/BirdiCore/NextAlarm.swift
    - Packages/BirdiCore/Sources/BirdiCore/Reconcile.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/AlarmActionsTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/NextAlarmTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ReconcileTests.swift
  modified: []

key-decisions:
  - "Only one skip is pending per alarm (the model stores one date); skipNext returns the spec unchanged while a skip is pending or the alarm is disabled"
  - "settingEnabled clears a pending skip in both directions, consistent with D-02 (CONTEXT discretion item on toggling)"
  - "reconcile flags a one-time alarm for disabling whenever its primary is alerting or due, even after the dismissal was recorded, so a crash between record and disable heals on the next launch"
  - "nextAlarmSummary reports canSkip, isImUpAvailable and the sunrise and I'm Up times for the upcoming occurrence's alarm only (D-04); a pending skip on another alarm does not change them"

patterns-established:
  - "Reconcile bucket contract: protected (never cancel), future (resyncPlan input), dismissed and unansweredWakeUpChecks (history and notifications), vanished (reschedule)"

requirements-completed: [ACT-01, ACT-02, ACT-03, SCHED-05, HOME-02]

coverage:
  - id: D1
    description: "Skip Next on a repeating alarm omits exactly that occurrence from the desired set, Undo restores it, one-time alarms are disabled instead, and only one skip is pending per alarm"
    requirement: ACT-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmActionsTests.swift#skipNextThenUndoThroughDesiredSet"
        status: pass
    human_judgment: false
  - id: D2
    description: "Edits and enable toggles clear a pending skip; an expired skip clears automatically"
    requirement: ACT-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmActionsTests.swift#applyingEditClearsPendingSkip"
        status: pass
    human_judgment: false
  - id: D3
    description: "I'm Up window opens at T minus sunrise duration or 30 minutes, with exact boundaries and a DST-spanning 1800 s window"
    requirement: ACT-02
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/NextAlarmTests.swift#ImUpWindowTests"
        status: pass
    human_judgment: false
  - id: D4
    description: "Next Alarm summary picks the single soonest ring across alarms, shows the earliest pending skip, honours early dismissals and returns nil with no enabled alarms"
    requirement: HOME-02
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/NextAlarmTests.swift#NextAlarmSummaryTests"
        status: pass
    human_judgment: false
  - id: D5
    description: "Reconcile deduplicates dismissals, protects alerting and late entries, reports vanished and unanswered entries, and flags rung one-time alarms for disabling"
    requirement: ACT-03
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ReconcileTests.swift#ReconcileTests"
        status: pass
    human_judgment: false
  - id: D6
    description: "One-time alarms that rang are reported for auto-disable"
    requirement: SCHED-05
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ReconcileTests.swift#oneTimeAlarmThatRangIsFlaggedForDisabling"
        status: pass
    human_judgment: false

duration: 4min
completed: 2026-12-18
status: complete
---

# Phase 01 Plan 03: Alarm Actions, Next Alarm Summary and Reconcile Summary

**Pure BirdiCore rules for undoable Skip Next, edit and toggle semantics, a DST-exact I'm Up window, the Next Alarm card summary, and a reconcile that protects ringing alarms while turning AlarmKit's live set into deduplicated dismissals and one-time auto-disables, proven by 41 new Swift Testing tests on Linux**

## Performance

- **Duration:** 4 min
- **Started:** 2026-12-18T06:46:33Z
- **Completed:** 2026-12-18T06:50:30Z
- **Tasks:** 3
- **Files modified:** 6 (all created)

## Accomplishments

- Skip Next, Undo, expired-skip clearing, edit and toggle rules (ACT-01, D-01, D-02), proven end to end through `desiredOccurrences`: exactly the skipped occurrence disappears and Undo brings it back.
- I'm Up window (D-03) as an elapsed-time offset, true at exactly the window start, false one second earlier and false at the fire time, and exactly 1800 s across the 2026-03-08 New York spring-forward.
- `nextAlarmSummary` (D-04, HOME-02) for the single soonest ring, with the earliest pending skip reported alongside for the Undo affordance.
- `reconcile` (ACT-03, SCHED-05, T-01-04) with a `protected` bucket so a resync can never cancel a ringing or late-firing alarm.
- Full suite is now 83 tests in 9 suites, all passing via `scripts/swift-test-core.sh` (was 42 after plan 01-01 and 51 after the first tracer commit).

## Task Commits

Each task followed TDD (failing test commit, then implementation commit):

1. **Task 1: Tracer - Skip Next, Undo, edit and toggle** - `f537acd` (test), `82d9a2b` (feat)
2. **Task 2: I'm Up window and Next Alarm summary** - `a981d77` (test), `4771bca` (feat)
3. **Task 3: Reconcile live AlarmKit state** - `157616b` (test), `a77fe0d` (feat)

**Plan metadata:** committed separately as `docs(01-03): complete ...` after this file.

## Files Created/Modified

- `Packages/BirdiCore/Sources/BirdiCore/AlarmActions.swift` - skip, undo, edit, toggle and I'm Up window functions
- `Packages/BirdiCore/Sources/BirdiCore/NextAlarm.swift` - `NextAlarmSummary` and `nextAlarmSummary`
- `Packages/BirdiCore/Sources/BirdiCore/Reconcile.swift` - `LiveAlarmState`, `LiveAlarm`, `ReconcileResult`, `reconcile`
- `Packages/BirdiCore/Tests/BirdiCoreTests/AlarmActionsTests.swift` - 9 tests
- `Packages/BirdiCore/Tests/BirdiCoreTests/NextAlarmTests.swift` - 15 tests in two suites
- `Packages/BirdiCore/Tests/BirdiCoreTests/ReconcileTests.swift` - 17 tests

## Decisions Made

- One pending skip per alarm: `canSkipNext` is false while `skippedOccurrence > now` or the alarm is disabled, and `skipNext` then returns the input unchanged.
- `settingEnabled` clears the skip in both directions (recorded as the CONTEXT discretion choice, consistent with D-02).
- `oneTimeAlarmIDsToDisable` keeps reporting an alarm after its dismissal was recorded in `recordedPrimaries`, so a crash between recording and disabling heals on the next replay. A one-time alarm whose primary is alerting counts as rung even if it is not yet due.
- The summary's `canSkip` is `canSkipNext` of the upcoming occurrence's alarm. If that alarm already holds a pending skip for a later date, `canSkip` is false even though a different occurrence is upcoming.

## Deviations from Plan

None - plan executed exactly as written. Two cosmetic test-data fixes were made before the RED commit of Task 3 (a Wake-Up Check fixture was moved to a 06:50 primary so its 06:55:30 fire time is before the test `now`); no production code changed because of them.

## Issues Encountered

None. Tests were run through the swift:6.2 podman image; each RED commit was confirmed to fail on missing symbols before implementing.

## Known Stubs

None.

## Threat Flags

None. T-01-04 is mitigated: alerting and past-but-live entries land in `protected`, and dismissals deduplicate on `OccurrenceRef`. T-01-SC: no package installs.

## What Could Not Be Verified

- Everything was verified on Linux only (swift:6.2 container). Nothing was built or run on iOS, so AlarmKit behaviour (live state values, late firing, replay on launch) that `reconcile` assumes is still unconfirmed until the FND-07 device spike and plans 01-09 and 01-11.
- The flagged assumptions in the plan (one pending skip per alarm, dismissedTime equal to fire time, one-time "rang" meaning primary time passed, earliest skip shown on the card) are implemented as written but are product assumptions, not tested against a device.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Plans 01-09, 01-11 and 01-13 can consume `skipNext`, `nextAlarmSummary` and `reconcile` through the signatures listed in the plan interfaces.
- Plan 01-04 edits other BirdiCore files; this plan touched only its own six files.

## Self-Check: PASSED

- All six files exist on disk; all six commits (`f537acd`, `82d9a2b`, `a981d77`, `4771bca`, `157616b`, `a77fe0d`) are ancestors of HEAD.
- `bash scripts/swift-test-core.sh`: 83 tests in 9 suites passed, exit 0. Acceptance greps passed for all three tasks.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

---
phase: 02-sunrise-engine-audio
plan: 05
subsystem: bedside-mode
tags: [alarmkit, live-alarm-updates, ring-detection, observation, xctest, swift-testing]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideCoordinator start/exitBedside, BedsideExitReason.alarmStopped, BedsideSession (plan 02-01)"
  - phase: 01-alarm-foundation
    provides: "AlarmScheduler.startObserving live loop and liveObserver, ScheduledOccurrenceStore, LabRegistry, FakeAlarmEngine"
provides:
  - "RingTracker (BirdiCore): ingest(_:targets:now:) -> [Event] with began/ended, sorted by id string, with a missed-alerting fallback"
  - "AlarmScheduler.ringObserver: a second hook on the one alarmUpdates loop, called right after liveObserver and before the debounce"
  - "BedsideCoordinator.handleLive(_:), ringingAlarmID and bedsideTargetID (both AlarmKit ids)"
  - "Bedside Mode exits with .alarmStopped when its alarm stops ringing, however it was stopped"
  - "AppServices.make wires scheduler.ringObserver to the coordinator"
affects: [02-06, 02-07, 02-08, 02-09, 02-10]

actuals:
  tokens: 6350
  tasks: 2
  commits: 3

plan_head_before: 96c316b971116b5759149667814425caa0f0ac57
plan_head_after: 9890366a2a16b60ec1f95a7acefee2ab945b04f9

tech-stack:
  added: []
  patterns:
    - "A pure BirdiCore tracker fed the live set, a targets map and an explicit now (no clock reads), the coordinator owning the one instance"
    - "A second observer hook beside an existing one instead of sharing it, so the recorder's liveObserver stays untouched"
    - "Re-resolve a cached AlarmKit id from the scheduler's entries on every live update while the occurrence is still scheduled"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/RingTracker.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/RingTrackerTests.swift
  modified:
    - Birdi/Services/AlarmScheduler.swift
    - Birdi/Services/BedsideCoordinator.swift
    - Birdi/App/AppServices.swift
    - BirdiTests/BedsideCoordinatorTests.swift
    - BirdiTests/AppServicesTests.swift

key-decisions:
  - "ringingAlarmID and bedsideTargetID hold AlarmKit ids (what the live stream carries), not Birdi alarm ids, because plan 02-08 matches the Active Alarm route against the alarmKitID"
  - "bedsideTargetID is cleared when the session ends, so a later session resolves its own target; ringingAlarmID is independent of any session and is set and cleared for every followed alarm"
  - "RingTracker lets the same id begin again after it ended (a snooze-like re-ring), and forgets ended ids once they are no longer targets so its sets cannot grow without bound"
  - "The 'missed alerting' fallback applies to every target, not only the Bedside one; the coordinator only acts on an end that matches ringingAlarmID or bedsideTargetID"

patterns-established:
  - "Coordinator tests build the rig with a TestClock on the New York calendar (Monday 2026-12-21 12:00), save the default alarm, resync, set liveAlarmDebounce to 60 s so no resync re-creates what a test removes, then drive the fake engine and waitUntil"

requirements-completed: [ACT-04]

duration: 27min
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 05: Ring Detection and the Bedside Exit Summary

**Birdi now sees its own alarm start and stop ringing on the alarmUpdates stream it already follows (no second subscription), and Bedside Mode exits and gives the brightness and auto-lock back when that alarm stops, whether Birdi, AlarmKit's banner or the Lock Screen stopped it.**

## Performance

- **Duration:** about 27 min (06:45 to 07:12 UTC, start estimated from the first guard run). About 18 min of that was two macOS CI runs, the only compiler for the app target.
- **Tasks:** 2 of 2
- **Files:** 7 changed (2 created, 5 modified), 390 insertions and 4 deletions
- **Commits:** 3 (measured from the ledger: `git rev-list --count 96c316b..HEAD`)

## Accomplishments

- **Tracer (Task 1):** `RingTracker` in BirdiCore remembers the ids it has seen alerting and the targets it already ended. A target going alerting gives `.began` once, alerting then absent (or back to scheduled) gives `.ended` once, and the end is reported even after the scheduler's resync has dropped the entry from the targets. Several events in one ingest are sorted by uuid string. `AlarmScheduler.ringObserver` is called right after `liveObserver` in the existing `startObserving()` loop and before the debounce, so a ringing alarm's entry is still in `scheduledEntries()`. `BedsideCoordinator.handleLive` builds the targets from the scheduler's entries minus `labRegistry.ids`, adds the cached Bedside target, ingests with `scheduler.now()`, keeps `ringingAlarmID` and exits with `.alarmStopped` when the ended id is the Bedside target and a session is active. `AppServices.make` installs the hook.
- **Missed alerting update (Task 2):** a target absent at or after its fire date that never alerted ends exactly once, so a missed update cannot leave a black, wake-locked screen. Absent before the fire date does nothing here (plan 02-10 owns the alarm-changed exit).
- **Lab exclusion (Task 2):** a lab alarm that is in the scheduler's store and the lab registry never sets `ringingAlarmID` and never ends Bedside Mode, so only the registry subtraction keeps it out.

```yaml
coverage:
  - id: D1
    description: "RingTracker: began once, ended once on disappear or snooze-like state, no event for strangers, absent-early gives nothing, absent-after-fire ends once, sorted events, re-ring begins again"
    requirement: ACT-04
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/RingTrackerTests.swift (8 tests, swift-test-core 263 passed)"
        status: pass
    human_judgment: false
  - id: D2
    description: "A ringing then stopped Bedside alarm in the fake engine closes Bedside Mode and restores brightness and auto-lock, driven by the live stream the recorder also uses"
    requirement: ACT-04
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testStoppingTheBedsideAlarmClosesBedsideModeAndGivesTheScreenBack (CI run 50994266273)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Lab alarms never produce ring events; a missed alerting update still ends Bedside Mode after the fire time; an early disappearance does not exit here"
    requirement: ACT-04
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift (3 new tests, 11 in the file, CI run 50995926747)"
        status: pass
    human_judgment: false
  - id: D4
    description: "scheduler.ringObserver installed beside the recorder's liveObserver"
    requirement: ACT-04
    verification:
      - kind: unit
        ref: "BirdiTests/AppServicesTests.swift#testTheRingHookIsInstalledBesideTheRecordersLiveObserver and #testTheWakeHistoryRecorderIsInstalledAndKeptAlive (CI run 50995926747)"
        status: pass
    human_judgment: false
  - id: D5
    description: "On a real device, stopping a ringing alarm from AlarmKit's banner or the Lock Screen closes Bedside Mode and brings the brightness back"
    verification: []
    human_judgment: true
    rationale: "The fake engine proves the logic; what AlarmKit actually pushes on a banner Stop (and how soon) is only observable on a deployed build. The plan marks the check non-blocking."
```

## Task Commits

1. **Task 1 (tracer), RED:** `82f973b` test(02-05): failing tests for ring tracking and the Bedside exit when the alarm stops
2. **Task 1 (tracer), GREEN:** `a242fa7` feat(02-05): leave Bedside Mode when the Bedside alarm stops ringing
3. **Task 2:** `9890366` test(02-05): lab alarms, a missed alerting update and the ring hook wiring (the three coordinator tests and the wiring test passed against the Task 1 implementation, so no `feat` or `fix` commit followed)

## TDD Gate Compliance

- **RED evidence, BirdiCore (valid):** the RED commit holds `RingTrackerTests` plus a placeholder `RingTracker` that returns no events, so the target fails on its assertions instead of at compile time. `bash scripts/swift-test-core.sh --filter RingTracker` exited 1 with 7 of 8 tests failing, for example `Expectation failed: (tracker.ingest([live(a, .alerting)], targets: targets, now: fire) -> []) == ([.began(a)] ...)` and `(tracker.ingest([], targets: targets, now: fire) -> []) == ([.ended(a)] ...)`. The eighth test (a target gone before its fire date gives nothing) passes against the placeholder because it asserts "no events"; it is a guard on the real implementation, not the RED target. Semantic assessment: the failing tests ran and failed on the planned assertions for the intended reason (no tracking yet), not on a load or fixture fault.
- **GREEN:** `bash scripts/swift-test-core.sh` passed with 263 tests in 21 suites (255 before).
- **RED for the app tests: not machine-validated.** The tracer coordinator test references `ringingAlarmID` and `bedsideTargetID`, which did not exist at the RED commit, so a RED run on macOS CI would end as a compile failure, which asserts nothing. The test commit precedes the implementation commit and the test was green on CI after implementation (run 50994266273). Same toolchain limit as plans 02-01 and 02-04, not a skipped step.
- **Task 2 tests were written after the implementation they cover** (the plan's Task 2 says to confirm the Task 1 code and add tests, fixing gaps in `handleLive` only). They passed first time on CI (run 50995926747), so they document behavior rather than drive new code; no defect was found. Their discriminating power was reasoned, not mutation-run: the lab test puts the lab id into the scheduler's store so that without the registry subtraction it would become a target and set `ringingAlarmID`.
- No REFACTOR commit was needed.

## Tracer Gate

After Task 1 (`a242fa7`) the automated verify passed (`swift-test-core.sh` 263 tests passed; `ci-verify.sh ci-macos.yml` success, run 50994266273), so the tracer was verified end to end before expansion. The tracer's `<human-check>` is "Not blocking", `autonomous: true`, no `blocking-human` gate and `human_verify_mode` is the default `end-of-phase`, so no checkpoint was raised; the on-device check is on the end-of-phase list below.

## Deviations from Plan

None - plan executed exactly as written. Judgment calls inside the plan's latitude:

- `ringingAlarmID` and `bedsideTargetID` hold AlarmKit ids (the plan types them as `UUID?` without saying which id); chosen to match plan 02-08, which compares against `alarmKitID`.
- `bedsideTargetID` is reset to nil in `sessionEnded()` so it cannot outlive its session.
- The tracker forgets ended targets that are no longer followed, and lets an id begin again after it ended (a re-ring after a snooze-like state).

**Total deviations:** 0 auto-fixed, 3 judgment calls. **Impact:** none on scope.

## Issues Encountered

- No local Swift toolchain for app code, so both app changes were first compiled by macOS CI (about 9 minutes each). Both passed first time.
- The exit reason `.alarmStopped` is not observable in a coordinator test: `BedsideCoordinator` ignores the reason in `onExit`, so the tests assert the visible result (session nil, route nil, brightness and auto-lock restored) rather than the reason value.
- The Bedside session keeps running while its alarm rings. That is by design here; the Active Alarm screen that takes over on `.began` is plan 02-08.
- `BedsideCoordinator.handleLive` runs for every live update, with or without a session, so `ringingAlarmID` is available to plan 02-08 even when Bedside Mode is not on.

## Known Stubs

None.

## Threat Flags

None. No new network, auth or file surface. T-02-12 (spoofing of ring targets) is mitigated: targets are Birdi's own scheduled entries minus `labRegistry.ids`, and the tracker ignores any id that is not a target (proved by `strangersAreIgnored` and the lab-alarm coordinator test). T-02-13 (a missed alerting update stranding Bedside Mode) is mitigated: absent at or after the fire date without alerting ends once (proved by `missedAlertingStillEnds` and the coordinator test).

## User Setup Required

None.

## On-device checks still to do (end of phase, non-blocking)

1. Start Bedside Mode on an alarm 2 minutes away, let it ring, tap Stop on AlarmKit's banner: Bedside Mode closes and the brightness and auto-lock come back.
2. Repeat, stopping the alarm from the Lock Screen and from inside Birdi.
3. Start Bedside Mode on an alarm, then ring a lab alarm from Settings > Diagnostics: Bedside Mode stays on.

## Next Phase Readiness

Plan 02-08 can route on `.began` and clear on `.ended` inside `handleLive`, reading `ringingAlarmID` and `bedsideTargetID` (AlarmKit ids). Plan 02-09 hooks `.began` there to call `session?.stopAudio()`. Plan 02-10 owns the exit when the Bedside alarm vanishes before its fire date.

## Self-Check: PASSED

Both created files exist (`RingTracker.swift`, `RingTrackerTests.swift`); all 3 commits (`82f973b`, `a242fa7`, `9890366`) are ancestors of HEAD; `bash scripts/check_guards.sh` prints `guards OK`; `bash scripts/swift-test-core.sh` passed 263 tests; `bash scripts/ci-verify.sh ci-macos.yml` succeeded on the final tree (run 50995926747); acceptance greps: `public struct RingTracker` 1, `@Test` in RingTrackerTests 8 (needs 5), `ringObserver` in AlarmScheduler 2 (needs 2), in AppServices 1 (needs 1), in AppServicesTests 2 (needs 1), `alarmStopped` in BedsideCoordinator 1, `labRegistry` in BedsideCoordinator 2, `func test` in BedsideCoordinatorTests 11 (needs 8).

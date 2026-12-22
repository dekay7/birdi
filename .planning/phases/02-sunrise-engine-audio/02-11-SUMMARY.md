---
phase: 02-sunrise-engine-audio
plan: 11
subsystem: ios
tags: [swift, uikit, screen-brightness, scene-phase, userdefaults, xctest, gap-closure]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideSession, BedsideCoordinator, the ScreenControlling seam and the call suspend and resume path (02-01 to 02-10)"
provides:
  - "ScreenControlling.capture() and a setBrightness that reports whether the write was made in the foreground"
  - "A saved brightness that survives until a restore is confirmed, and wins over the current reading"
  - "A FakeScreen that drops writes off the foreground, like the real screen"
affects: [bedside-mode, phase-02-verification, phase-03-challenges]

actuals:
  tokens: 7361
  tasks: 2
  commits: 4

commits: 4
plan_head_before: 4c66064a395371ec8c615f9d0958ab9c388f31b3
plan_head_after: 3de81cfbc51f8dc3809aad02ce0f754ec3d10702

tech-stack:
  added: []
  patterns:
    - "A device write that iOS may drop returns whether it can be trusted, and the stored value is deleted only then"
    - "A fake models what the device refuses, not only what it accepts"

key-files:
  created: []
  modified:
    - Birdi/Services/ScreenControlling.swift
    - Birdi/Services/BedsideSession.swift
    - Birdi/Services/BedsideCoordinator.swift
    - BirdiTests/BedsideCoordinatorTests.swift
    - BirdiTests/AudioEngineTests.swift

key-decisions:
  - "02-11: the saved brightness is deleted only after a write made in the foreground; .active and launch finish the restore (D-23)"
  - "02-11: a saved value that is not yet confirmed wins over the current reading on enter and resume, so the dimmed value is never saved as the person's"

patterns-established:
  - "Tests leave Birdi with leave() and comeBack(), which move the fake screen off the foreground before the scene phases arrive"

requirements-completed: [BED-02]

coverage:
  - id: D1
    description: "Leaving Birdi ends Bedside Mode, turns auto-lock back on, and the next open gives the brightness back"
    requirement: "BED-02"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testLeavingBirdiEndsBedsideModeAndTheNextOpenRestoresTheBrightness"
        status: pass
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testTheBackgroundWithNoCallStillEndsBedsideMode"
        status: pass
    human_judgment: false
  - id: D2
    description: "An alarm stopped off the foreground, or a killed run, restores the brightness at the next open"
    requirement: "BED-02"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testAnAlarmStoppedWhileTheSceneIsInactiveRestoresTheBrightnessAtTheNextActive"
        status: pass
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testARunKilledAfterGoingToTheBackgroundRestoresTheBrightnessAfterARelaunch"
        status: pass
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testAnAlarmStoppedDuringACallInTheBackgroundRestoresTheBrightnessAtTheNextOpen"
        status: pass
    human_judgment: false
  - id: D3
    description: "A phone call followed by Slide to Wake restores the brightness from before Bedside Mode"
    requirement: "BED-02"
    verification:
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testACallThenSlideToWakeRestoresTheBrightnessFromBeforeBedsideMode"
        status: pass
    human_judgment: false
  - id: D4
    description: "A scene that only turns inactive restores nothing and gets no peek or ramp writes"
    requirement: "BED-02"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testAnInactiveSceneKeepsBedsideModeRunning"
        status: pass
    human_judgment: false
  - id: D5
    description: "On a real iPhone, the old brightness comes back at once on swipe home, or else when Birdi is next opened"
    requirement: "BED-02"
    verification: []
    human_judgment: true
    rationale: "UIKitScreen runs only on a phone. CI proves the rule on the fake; only a device shows whether iOS accepts a brightness write from the background."

duration: 45min
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 11: Brightness restore off the foreground Summary

**Bedside Mode now keeps the saved brightness until a restore made in the foreground confirms it, so leaving Birdi, a killed run or a phone call no longer loses the person's brightness.**

CR-01 from 02-REVIEW.md is fixed, which covers both gaps in 02-VERIFICATION.md as tested on the fake screen. WR-01 to WR-07 and the info items were left alone.

## Performance

- **Duration:** 45 min, mostly waiting on four macOS CI runs
- **Started:** 2026-12-22T17:54:41Z
- **Completed:** 2026-12-22T18:39:27Z
- **Tasks:** 2
- **Files modified:** 5

## Accomplishments

- `ScreenControlling` gained `capture()`, and `setBrightness` returns true only for a write made in the foreground.
- `restoreScreen()` and `recoverSavedBrightness` delete the saved value only after such a write.
- `takeScreen()` prefers a saved value over the current reading, on entry and on resume.
- Ramp and peek writes happen only in the foreground.
- `FakeScreen` now drops writes off the foreground, which is why the old tests missed the defect.

## Task Commits

1. **Task 1: restore at the next open** - `071c11e` (test), `043c25e` (fix)
2. **Task 2: a call, then Slide to Wake** - `9a888d9` (test), `3de81cf` (fix)

## CI Evidence

| Gate | Commit | ci-macos.yml run | Result |
|------|--------|------------------|--------|
| Task 1 RED | `071c11e` | 51129298321 | failure: compiled; 415 tests, 11 assertion failures, 0 unexpected |
| Task 1 GREEN | `043c25e` | 51132060338 | success |
| Task 2 RED | `9a888d9` | 51134766910 | failure: compiled; 416 tests, 5 assertion failures, 0 unexpected |
| Task 2 GREEN | `3de81cf` | 51136742162 | success: 416 tests, 0 failures |

`bash scripts/check_guards.sh` printed "guards OK" for each task. BirdiCore did not change. All acceptance-criteria counts pass (`func test` in AudioEngineTests.swift is 29).

**Task 1 RED, failing tests:**
- BedsideCoordinatorTests: `testLeavingBirdiEndsBedsideModeAndTheNextOpenRestoresTheBrightness`, `testAnAlarmStoppedWhileTheSceneIsInactiveRestoresTheBrightnessAtTheNextActive`, `testARunKilledAfterGoingToTheBackgroundRestoresTheBrightnessAfterARelaunch`, `testAnInactiveSceneKeepsBedsideModeRunning`
- AudioEngineTests: `testAnAlarmStoppedDuringACallInTheBackgroundRestoresTheBrightnessAtTheNextOpen`, `testReturningAtOrAfterTheAlarmTimeEndsBedsideMode`, `testTheBackgroundWithNoCallStillEndsBedsideMode`

**Task 2 RED, failing tests:**
- `testACallThenSlideToWakeRestoresTheBrightnessFromBeforeBedsideMode` (restored 0.125, expected 0.6)
- `testSuspendingGivesTheScreenBackAndResumingTakesItAgain`
- `testTheBackgroundDuringACallSuspendsAndReturningBeforeTheAlarmResumes`

`testExitingASuspendedSessionLeavesTheScreenAsThePersonHasIt` passed at once in the Task 2 RED run, because Task 1 already covers it.

## Decisions Made

None beyond D-23. The plan's accepted trade-off is stated once, at `restoreScreen()`: a repeated restore at the next open can override a brightness the person chose in between.

## Deviations from Plan

The code and tests follow the plan. Two process points differ from the executor's defaults:

1. **Tracer checkpoint not raised.** Task 1 carries a `<human-check>`, which by default stops an interactive run. The plan marks it "Not blocking" and it needs a TestFlight build that does not exist yet, so execution continued. It is D5 in the coverage block, for end-of-phase review. It was not added to `.planning/WINDOWS.md`.
2. **RED evidence not machine-validated.** `tdd.md` lists no XCTest adapter, so `check tdd-red-evidence` was not run. The RED evidence is the CI run results and assertion messages above. `workflow.tdd_mode` is off.

**Total deviations:** 0 auto-fixed. **Impact:** none on the code; one device check is still open.

## Issues Encountered

None.

## Known Stubs

None.

## User Setup Required

None - no external service configuration required.

## Human Check Still Open

Not blocking. On a TestFlight build that includes `3de81cf`: start Bedside Mode, then swipe home. Note whether the old brightness comes back at once. If not, open Birdi and check that it comes back then. Which of the two happens shows whether iOS accepts a brightness write from the background.

## Next Phase Readiness

- Plan 02-12 is next.
- BED-02 stays open in REQUIREMENTS.md until the phase verifier passes it.

## Self-Check: PASSED

- Commits `071c11e`, `043c25e`, `9a888d9`, `3de81cf` are ancestors of HEAD.
- All five modified files exist.

---
*Phase: 02-sunrise-engine-audio*
*Completed: 2026-12-22*

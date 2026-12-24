---
phase: 02-sunrise-engine-audio
plan: 13
subsystem: ios
tags: [swift, swiftui, scene-phase, screen-brightness, xctest, gap-closure]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "Confirmed-restore rule for the saved brightness (02-11) and the call suspend rule (02-12)"
provides:
  - "BedsideSession.lendBrightness() and takeBrightnessBack()"
  - "The old brightness is written on .inactive and the screen dims again on .active"
  - "FakeScreen.takesInactiveWrites for a write that lands while Birdi is not active"
  - "D-23 amended in 02-CONTEXT.md and UAT test 2 reworded"
affects: [bedside-mode, phase-02-verification, phase-02-uat]

# Actuals (#2632): chars/4 over the realized diff
actuals:
  tokens: 4426
  tasks: 2
  commits: 4

commits: 4
plan_head_before: ee836e1a794773fda8399d966b835d036af64246
plan_head_after: 440e346d3aa6777d6d02e007fa67eac5d5ac42bc

tech-stack:
  added: []
  patterns:
    - "Lend and take back: a flag in the session blocks its own brightness writes while the user's value is on screen"

key-files:
  created: []
  modified:
    - Birdi/Services/BedsideSession.swift
    - Birdi/Services/BedsideCoordinator.swift
    - Birdi/Services/ScreenControlling.swift
    - Birdi/App/BirdiApp.swift
    - BirdiTests/BedsideCoordinatorTests.swift
    - .planning/phases/02-sunrise-engine-audio/02-CONTEXT.md
    - .planning/phases/02-sunrise-engine-audio/02-UAT.md

key-decisions:
  - "02-13: Birdi writes the saved brightness on .inactive, call or no call, and writes none of its own until the scene is active again (D-23 amended 2026-12-24)"
  - "02-13: lending changes the brightness only; the saved value and the auto-lock setting stay as they are"

patterns-established:
  - "Tests set FakeScreen.takesInactiveWrites to play iOS accepting a write while Birdi is visible but not active"

requirements-completed: [BED-02]

coverage:
  - id: D1
    description: "Leaving the active state with no call writes the old brightness at once, and becoming active again dims the screen"
    requirement: "BED-02"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testLeavingTheActiveStateGivesTheBrightnessBackAndReturningDimsAgain"
        status: pass
    human_judgment: false
  - id: D2
    description: "During a call, the old brightness is written before the background, and the sunrise continues on return"
    requirement: "BED-02"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testLeavingDuringACallGivesTheBrightnessBackBeforeTheBackground"
        status: pass
    human_judgment: false
  - id: D3
    description: "While the brightness is lent, neither the tick nor a peek changes it"
    requirement: "BED-02"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testATickWhileTheSceneIsInactiveLeavesTheBrightnessAlone"
        status: pass
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testAnInactiveSceneKeepsBedsideModeRunning"
        status: pass
    human_judgment: false
  - id: D4
    description: "With Birdi open and active, a minimized call does not brighten the screen"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testACallWithBirdiOpenKeepsTheScreenDim"
        status: pass
    human_judgment: false
  - id: D5
    description: "D-23 in 02-CONTEXT.md and UAT test 2 say what Birdi now does"
    verification:
      - kind: other
        ref: "grep -c 'D-23 (amended 2026-12-24)' .planning/phases/02-sunrise-engine-audio/02-CONTEXT.md"
        status: pass
    human_judgment: false
  - id: D6
    description: "On a phone, iOS takes the brightness write as Birdi leaves (G-02-2, G-02-17)"
    requirement: "BED-02"
    verification: []
    human_judgment: true
    rationale: "Apple's documentation does not say whether a write on .inactive is accepted. Only a device shows it."

duration: 49min
completed: 2026-12-24
status: complete
---

# Phase 2 Plan 13: Brightness Back When Birdi Is Not Active Summary

**Bedside Mode now writes the user's brightness back on `.inactive`, with or without a phone call, and dims again on `.active`. It is proven on the fake screen, not yet on a phone.**

## Performance

- **Duration:** about 49 min, mostly waiting for CI
- **Started:** 2026-12-24T23:08:36Z
- **Completed:** 2026-12-24T23:57:47Z
- **Tasks:** 2
- **Files modified:** 7

## Accomplishments

- `.inactive` writes the saved brightness through `lendBrightness()`; the session keeps running, auto-lock stays off and the saved value is kept.
- `.active` dims to the level for the current time through `takeBrightnessBack()`; a suspended session resumes as before.
- The one second tick and a peek write nothing while the brightness is lent, also when the screen still counts as foreground.
- D-23 and UAT test 2 now match the code.

## Task Commits

1. **Task 1 (RED): failing tests** - `cadd4eb` (test)
2. **Task 1 (GREEN): restore on inactive, dim on active** - `6852ade` (fix)
3. **Task 2: edge tests** - `0f583f2` (test)
4. **Task 2: D-23 and UAT test 2** - `440e346` (docs)

## CI Evidence

All runs are `ci-macos.yml`.

| Run | Tree | Result |
|-----|------|--------|
| 51683809908 | RED (`cadd4eb` code) | Compiled; 423 tests, 3 failures, all on the 0.6 brightness assertions of the two new tests |
| 51685426814 | GREEN working tree | success |
| 51686302090 | `6852ade`, tracer re-check | success |
| 51687369080 | Lent check removed from `applyBrightness` (working tree only) | 425 tests, 1 failure: the tick test, `[0.0, 0.125, 0.6, 0.125]` is not `[0.0, 0.125, 0.6]` |
| 51689002764 | Lent check back, with the edge tests | success |

The lent check is back: `applyBrightness` in `0f583f2` has it, and `git diff` of the source file against the GREEN commit was empty. `bash scripts/check_guards.sh` printed `guards OK`.

RED evidence, assessed by reading the assertions: the call test failed with `("0.125") is not equal to ("0.6")` at both of its 0.6 checks, and the no-call test with `("0.0") is not equal to ("0.6")`. `gsd_run check tdd-red-evidence` was not run: `tdd_mode` is off and the classifier has no adapter for XCTest console output.

## Decisions Made

None beyond the plan and the user's decision of 2026-12-24 recorded in it.

## Deviations from Plan

None in what was built. One ordering note: the GREEN edits were written in the working tree while the RED run was still going, and were committed only after that run had failed as expected.

## Known Limits

- A brightness the user sets in Control Center during Bedside Mode is not kept. Bedside Mode still ends with the brightness from before it started, the trade-off accepted in 02-11.
- A leave is not confirmed, because a write off the foreground is never reported as done. The next open writes the saved value once more (D-23).

## Device Checks Still Open

Not blocking, on a TestFlight build, with the full steps in the plan's `<human-check>` blocks:

1. Swipe home from Bedside Mode with no call: is the old brightness back on the Home Screen at once? (G-02-2)
2. The same during a call, then return to Birdi. (G-02-17)
3. Control Center brightens and dims again; the screen stays at full brightness when the alarm rings.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Ready for 02-14.
- If iOS drops the write on `.inactive`, the restores on `.background` and at the next open still apply, and G-02-2 stays open.
- BED-02 is not marked complete in REQUIREMENTS.md: this is a gap closure plan, so the phase verifier settles it.

## Self-Check: PASSED

The four task commits are ancestors of HEAD and the listed source files exist.

---
*Phase: 02-sunrise-engine-audio*
*Completed: 2026-12-24*

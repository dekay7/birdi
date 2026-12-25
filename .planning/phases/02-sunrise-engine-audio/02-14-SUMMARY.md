---
phase: 02-sunrise-engine-audio
plan: 14
subsystem: ios
tags: [swift, swiftui, uikit, uiwindow, alarmkit, xctest, gap-closure]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideCoordinator route and session (02-06, 02-08); brightness lent while not active (02-13)"
provides:
  - "ActiveAlarmWindow and View.activeAlarmWindow(_:): the Active Alarm one level above alerts"
  - "The Bedside cover follows the session and shows only BedsideView"
  - "coverDismissed() ends Bedside Mode and keeps an Active Alarm route"
  - "ActiveAlarmWindowTests with real sheets and windows on the simulator"
  - "D-25 in 02-CONTEXT.md; WR-07 marked fixed"
affects: [bedside-mode, phase-02-verification, phase-02-uat, phase-03-heavy-sleeper]

# Actuals (#2632): chars/4 over the realized diff
actuals:
  tokens: 8405
  tasks: 2
  commits: 5

commits: 5
plan_head_before: 84a12c2c8089ae186f974dba5e46b8f4eefebcab
plan_head_after: 353eab14486cf2cb934d4c10bb48dc70d8ea95e7

tech-stack:
  added: []
  patterns:
    - "A surface that must beat every sheet, cover and alert gets its own UIWindow, driven by a modifier on the root view"

key-files:
  created:
    - Birdi/Views/Bedside/ActiveAlarmWindow.swift
    - BirdiTests/ActiveAlarmWindowTests.swift
  modified:
    - Birdi/Views/Bedside/BedsideCover.swift
    - Birdi/App/BirdiApp.swift
    - Birdi/Services/BedsideCoordinator.swift
    - BirdiTests/BedsideCoordinatorTests.swift
    - .planning/phases/02-sunrise-engine-audio/02-CONTEXT.md
    - .planning/phases/02-sunrise-engine-audio/02-UI-SPEC.md
    - .planning/phases/02-sunrise-engine-audio/02-REVIEW-DISPOSITION.md

key-decisions:
  - "02-14: the Active Alarm shows in a window of its own above sheets, covers and alerts; nothing underneath is closed (D-25)"
  - "02-14: a system dismissal of the Bedside cover ends Bedside Mode only; the Active Alarm closes by Slide to Wake or when the ring ends"

patterns-established:
  - "Presentation behavior is tested by hosting views in a test UIWindow and reading what UIKit presented, not the route alone"

requirements-completed: [ACT-04]

coverage:
  - id: D1
    description: "With the alarm editor open, a ring shows the Active Alarm window above it, and the same sheet is still presented after the ring stops"
    requirement: "ACT-04"
    verification:
      - kind: integration
        ref: "BirdiTests/ActiveAlarmWindowTests.swift#testTheActiveAlarmShowsAboveAnOpenAlarmEditorAndLeavesItOpen"
        status: pass
    human_judgment: false
  - id: D2
    description: "With Settings open, a ring shows the Active Alarm window above it, and the sheet stays"
    requirement: "ACT-04"
    verification:
      - kind: integration
        ref: "BirdiTests/ActiveAlarmWindowTests.swift#testTheActiveAlarmShowsAboveOpenSettings"
        status: pass
    human_judgment: false
  - id: D3
    description: "In Bedside Mode the window appears over the cover, and the slide closes both, stops the alarm and gives the brightness back"
    requirement: "ACT-04"
    verification:
      - kind: integration
        ref: "BirdiTests/ActiveAlarmWindowTests.swift#testARingInBedsideModeShowsTheActiveAlarmAboveTheBedsideCover"
        status: pass
    human_judgment: false
  - id: D4
    description: "The system taking the Bedside cover down ends Bedside Mode and keeps the Active Alarm until the ring ends"
    requirement: "ACT-04"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testTheSystemTakingTheCoverDownEndsBedsideModeAndKeepsTheActiveAlarm"
        status: pass
    human_judgment: false
  - id: D5
    description: "D-25 is recorded, UI-SPEC section 5 describes the window, and WR-07 is fixed in the review disposition"
    verification:
      - kind: other
        ref: "grep -c 'D-25' .planning/phases/02-sunrise-engine-audio/02-CONTEXT.md"
        status: pass
    human_judgment: false
  - id: D6
    description: "On a phone, the window covers the keyboard, the finger slide works, and stopping from AlarmKit's banner closes the view"
    requirement: "ACT-04"
    verification: []
    human_judgment: true
    rationale: "CI has no AlarmKit banner, no real keyboard and no finger on the slider (G-02-20)."

duration: 45min
completed: 2026-12-25
status: complete
---

# Phase 2 Plan 14: Active Alarm Above Open Sheets Summary

**A ringing alarm now shows Slide to Wake in its own window above the alarm editor, Settings and the Bedside cover, and what was open stays open. It is proven in the simulator, not yet on a phone.**

## Performance

- **Duration:** about 45 min, mostly waiting for CI
- **Started:** 2026-12-24T23:59:24Z
- **Completed:** 2026-12-25T00:44:00Z
- **Tasks:** 2
- **Files modified:** 9

## Accomplishments

- `ActiveAlarmWindow` puts the Active Alarm one level above alerts, so sheets, covers and dialogs are all underneath it. Unsaved edits are not touched.
- The Bedside cover now follows the session and only shows Bedside Mode.
- Dismissing that cover no longer clears a ringing alarm's view.
- New tests put the real editor, Settings and Bedside cover on screen and failed or passed on what UIKit presented.

## Task Commits

1. **Task 1 (RED): tests with real sheets** - `fcd7506` (test)
2. **Task 1 (GREEN): the Active Alarm window** - `d017282` (fix)
3. **Task 2 (RED): keep the Active Alarm when the cover goes** - `21ab58e` (test)
4. **Task 2 (GREEN): coverDismissed and comments** - `fc28c0f` (fix)
5. **Task 2: D-25, UI-SPEC and WR-07** - `353eab1` (docs)

## CI Evidence

All runs are `ci-macos.yml`.

| Run | Tree | Result |
|-----|------|--------|
| 51690475114 | Task 1 RED (`fcd7506`) | Compiled; 427 tests, 4 failures. Both new tests presented their sheet and failed on "the Active Alarm window did not appear", then on the unwrap of that window |
| 51692215611 | Task 1 GREEN working tree, with a temporary status bar print | success; 427 tests, 0 failures |
| 51693574197 | `d017282`, tracer re-check | success |
| 51694567500 | Task 2 RED (`21ab58e`) | 428 tests, 2 failures, both route assertions in the cover test (`nil` where the Active Alarm was expected) |
| 51695502857 | Task 2 GREEN working tree (code of `fc28c0f`) | success; 428 tests, 0 failures |

- The Bedside window test (`testARingInBedsideModeShowsTheActiveAlarmAboveTheBedsideCover`) passed at once in run 51694567500, as the plan allowed: Task 1 had already built that behavior.
- The temporary print showed `isStatusBarHidden` true with the window up, in both sheet tests. The print was removed before the commit.
- RED evidence was assessed by reading the failing assertions. `gsd_run check tdd-red-evidence` was not run: `tdd_mode` is off and the classifier has no adapter for XCTest console output.
- `bash scripts/check_guards.sh` printed `guards OK`.

## Decisions Made

None beyond the plan and the user's decision of 2026-12-24 recorded in it.

## Deviations from Plan

None in what was built. Two small additions:

- The two Motion Summary rows in 02-UI-SPEC.md that named a cover crossfade and fade now name the window fade, so they agree with section 5.
- As in 02-13, the GREEN edits of each task were written while its RED run was still going, and were committed only after that run had failed as expected.

## Known Limits

- WR-01, WR-02 and WR-03 from 02-REVIEW.md stay open, as the plan required. With WR-01, going to the background with no Bedside session still removes the Active Alarm for a ring that is still sounding.
- How the Bedside cover looks while it slides away under the fading window was not checked by eye.
- VoiceOver on the new window was not checked.

## Device Checks Still Open

Not blocking, on a TestFlight build, with the full steps in the plan's `<human-check>` blocks:

1. Let an alarm ring with the editor open and the keyboard up. The view should cover both, and the typed label should still be there after the slide.
2. Let an alarm ring with Settings open, on Alarms Home, and in Bedside Mode. Stop one of them on AlarmKit's banner.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Ready for 02-15.
- ACT-04 is not marked complete in REQUIREMENTS.md by this plan: it is a gap closure plan, so the phase verifier settles it.

---
*Phase: 02-sunrise-engine-audio*
*Completed: 2026-12-25*

## Self-Check: PASSED

The five task commits are ancestors of HEAD and the created files exist.

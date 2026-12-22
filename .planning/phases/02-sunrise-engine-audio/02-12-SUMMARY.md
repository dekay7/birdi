---
phase: 02-sunrise-engine-audio
plan: 12
subsystem: ios
tags: [swift, callkit, cxcallobserver, scene-phase, xctest, gap-closure]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideSession suspend and resume, the background rule, and FakeScreen off the foreground (02-09, 02-11)"
provides:
  - "CallObserving seam with SystemCallObserver over CXCallObserver and FakeCalls"
  - "BedsideEnvironment.calls, real in live() and fake by default"
  - "A background rule that suspends Bedside Mode while a call is active"
affects: [bedside-mode, phase-02-verification, release-distribution]

actuals:
  tokens: 2378
  tasks: 2
  commits: 4

commits: 4
plan_head_before: 9ad5b861a87ab437521674d2696547e22b6b1e27
plan_head_after: 95a2d3d7dec8a462b5435e8c2353e28d3ab0a85e

tech-stack:
  added: [CallKit]
  patterns:
    - "A system framework is imported in one file, behind a protocol with a fake that is the default"

key-files:
  created:
    - Birdi/Services/CallObserver.swift
  modified:
    - Birdi/Services/BedsideSession.swift
    - Birdi/Services/BedsideCoordinator.swift
    - Birdi/App/BirdiApp.swift
    - BirdiTests/BedsideCoordinatorTests.swift
    - .planning/PROJECT.md

key-decisions:
  - "02-12: an active call, or an interrupted sound, suspends Bedside Mode in the background; isAudioInterrupted stays for interruptions that are not calls (D-24)"
  - "02-12: CallKit is imported only in CallObserver.swift and only one Bool leaves it; the mainland China App Store limit is in PROJECT.md"

patterns-established:
  - "Tests set FakeCalls.hasActiveCall before leave() to play a phone call"

requirements-completed: [BED-01, AUD-03]

coverage:
  - id: D1
    description: "A call before the sunrise window suspends Bedside Mode with no Home notice, and returning with the call still active resumes it"
    requirement: "BED-01"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testACallBeforeTheSunriseWindowSuspendsBedsideModeAndReturningResumesIt"
        status: pass
    human_judgment: false
  - id: D2
    description: "A call on an alarm with no pre-alarm sound suspends Bedside Mode, and the sunrise continues at the level for the current time"
    requirement: "BED-01"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testACallOnAnAlarmWithNoPreAlarmSoundSuspendsBedsideMode"
        status: pass
    human_judgment: false
  - id: D3
    description: "A call that ends while Birdi is away still resumes, and returning at the alarm time ends Bedside Mode"
    requirement: "AUD-03"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testACallThatEndsWhileBirdiIsAwayStillResumesBedsideMode"
        status: pass
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testReturningFromACallAtTheAlarmTimeEndsBedsideMode"
        status: pass
    human_judgment: false
  - id: D4
    description: "With no call active, leaving Birdi still ends Bedside Mode, also after an earlier call"
    requirement: "BED-01"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testLeavingBirdiAfterTheCallIsOverEndsBedsideMode"
        status: pass
    human_judgment: false
  - id: D5
    description: "The CallKit limit for mainland China is listed under Constraints in PROJECT.md"
    verification:
      - kind: other
        ref: "grep -c 'mainland China' .planning/PROJECT.md"
        status: pass
    human_judgment: false
  - id: D6
    description: "On a real iPhone, a call answered from the banner or the full-screen view can be minimized and Bedside Mode stays on"
    requirement: "BED-01"
    verification: []
    human_judgment: true
    rationale: "SystemCallObserver runs only on a phone. CI proves the rule on FakeCalls; only a device shows whether iOS lists the call before Birdi reaches the background."

duration: 29min
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 12: A phone call keeps Bedside Mode on Summary

**While a call is active, leaving Birdi now suspends Bedside Mode instead of ending it, at any time of night and with or without pre-alarm sound, using `CXCallObserver` behind a `CallObserving` seam (D-24).**

This closes the gap 02-09 recorded. It is proven on the fake calls and fake screen; the two device checks below are still open.

## Performance

- **Duration:** 29 min, mostly waiting on three macOS CI runs
- **Started:** 2026-12-22T18:40:37Z
- **Completed:** 2026-12-22T19:09:00Z
- **Tasks:** 2
- **Files modified:** 6

## Accomplishments

- `CallObserver.swift` holds `CallObserving`, `SystemCallObserver` and `FakeCalls`. It reads only whether a call has not ended, sets no delegate and stores nothing.
- `handleScenePhase(.background)` also suspends when `environment.calls.hasActiveCall` is true. The `.active` and `.inactive` behavior did not change.
- Five tests cover the call before the window, the alarm with no sound, the call that ends while Birdi is away, the return at the alarm time, and leaving again after the call.
- PROJECT.md records that CallKit is not allowed in apps on the mainland China App Store.

## Task Commits

1. **Task 1: a call before the sunrise window leaves Bedside Mode on** - `9fa032f` (test), `88111b2` (feat)
2. **Task 2: pin the edges and record the CallKit limit** - `4361f4a` (test), `95a2d3d` (docs)

## CI Evidence

| Gate | Commit | ci-macos.yml run | Result |
|------|--------|------------------|--------|
| Task 1 RED | `9fa032f` | 51139121617 | failure: compiled; 418 tests, 10 assertion failures, 0 unexpected |
| Task 1 GREEN | `88111b2` | 51141116060 | success: 418 tests, 0 failures |
| Task 2 | working tree later committed as `4361f4a` and `95a2d3d` | 51143168581 | success: 421 tests, 0 failures |

**RED entry:** all 10 failures are in `testACallBeforeTheSunriseWindowSuspendsBedsideModeAndReturningResumesIt` and `testACallOnAnAlarmWithNoPreAlarmSoundSuspendsBedsideMode`. The first failing assertion of each is `("nil") is not equal to ("Optional(true)")` on `session?.isSuspended`: the session had ended when Birdi left, which is the planned reason.

The three Task 2 tests passed at once, as the plan expected.

`bash scripts/check_guards.sh` printed "guards OK" for each task. BirdiCore did not change. All acceptance-criteria counts pass.

## Decisions Made

None beyond D-24. The plan's accepted debt stands: two signals (`hasActiveCall` and `isAudioInterrupted`) feed one rule. Drop the older one if a device run shows it suspends Bedside Mode when it should end.

## Deviations from Plan

The code and tests follow the plan. Two process points differ from the executor's defaults:

1. **Tracer check.** Task 1's `<verify>` is automated only, so no checkpoint was raised. The GREEN run on `88111b2` served as the end-to-end check and was not run a second time.
2. **RED evidence not machine-validated.** `tdd.md` lists no XCTest adapter, so `check tdd-red-evidence` was not run. The evidence is the CI run and assertion messages above.

**Total deviations:** 0 auto-fixed. **Impact:** none on the code.

## Issues Encountered

None.

## Known Stubs

None.

## Known Limits

- If iOS kills Birdi during a long call, Bedside Mode does not come back by itself. The AlarmKit alarm still rings, and 02-11 gives the brightness back at the next open.
- Returning with a call still active restarts the tick loop, so inside the sound's window the player will try to start. `SystemAudioPlayer` expects iOS to refuse that during a call and retries every 5 seconds. No test or device run here covers it; the second device check asks about it.

## User Setup Required

None - no external service configuration required. CallKit's call observer needs no permission, entitlement, Info.plist key or background mode.

## Human Checks Still Open

Not blocking. Both need a TestFlight build that includes `88111b2`.

1. Well before the sunrise window, with Bedside Mode on, have someone call you. Answer from the banner and minimize the call. The Bedside clock stays and the call goes on. Hang up, swipe up, and the old brightness is back.
2. Set incoming calls to Full Screen in the iPhone's Phone settings and repeat. Answer on the full-screen call view, minimize it and go back to Birdi. Bedside Mode is still on. Note whether the call screen was bright enough to use, and whether a pre-alarm sound ever played over a call.

They are listed here for end-of-phase review and were not added to `.planning/WINDOWS.md`.

## Next Phase Readiness

- This was the last plan of Phase 2. Phase verification is next.
- The device checks from 02-11 and 02-12 can share one TestFlight build.

## Self-Check: PASSED

- Commits `9fa032f`, `88111b2`, `4361f4a`, `95a2d3d` are ancestors of HEAD.
- The created file and all five modified files exist.

---
*Phase: 02-sunrise-engine-audio*
*Completed: 2026-12-22*

---
phase: 02-sunrise-engine-audio
plan: 01
subsystem: bedside-mode
tags: [swiftui, uikit, brightness, idle-timer, fullscreencover, observation, xctest, swift-testing]

requires:
  - phase: 01-alarm-foundation
    provides: "WakeUpPromptCoordinator (Sleeper, weak services pattern), WakeUpPromptCover root cover pattern, AppServices.make composition root, NextAlarmCardModel"
provides:
  - "BedsideText copy and clock accessibility label in BirdiCore"
  - "ScreenControlling seam with UIKitScreen (foreground window scene) and FakeScreen"
  - "BedsideSession: enter/exit funnel that saves and restores brightness and auto-lock, plus launch recovery"
  - "BedsideCoordinator: start, exitBedside, handleScenePhase, recoverIfNeeded, one BedsideRoute"
  - "BedsideView black OLED cover with dim red clock and swipe-up exit, and the root bedsideCover modifier"
  - "Start Bedside Mode button on the Next Alarm card"
  - "AppServices.bedside and make(... bedsideEnvironment:)"
  - "Guard 13 no-uiscreen-main"
affects: [02-02, 02-03, 02-04, 02-05, 02-06, 02-07, 02-08, 02-09, 02-10]

actuals:
  tokens: 9050
  tasks: 3
  commits: 5

plan_head_before: b92cfc9d701d231fcff3655a6ae745b5c1cb855f
plan_head_after: c5e3ab9f7fe9c06a6c9157f2e37b6054bff50b2d

tech-stack:
  added: []
  patterns:
    - "Protocol + real + Fake in one file for device state (ScreenControlling), copied from AlarmEngine"
    - "One idempotent exit funnel (BedsideSession.exit) as the only place that gives the screen back"
    - "Persisted crash-recovery key (birdi.bedside.savedBrightness) restored on launch and on scene active"
    - "Root fullScreenCover(item:) bound to a coordinator route enum, in the shape of WakeUpPromptCover"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/BedsideText.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/BedsideTextTests.swift
    - Birdi/Services/ScreenControlling.swift
    - Birdi/Services/BedsideSession.swift
    - Birdi/Services/BedsideCoordinator.swift
    - Birdi/Views/Bedside/BedsideView.swift
    - Birdi/Views/Bedside/BedsideCover.swift
    - BirdiTests/BedsideSessionTests.swift
    - BirdiTests/BedsideCoordinatorTests.swift
  modified:
    - Birdi/Views/Home/NextAlarmCard.swift
    - Birdi/App/BirdiApp.swift
    - Birdi/App/AppServices.swift
    - BirdiTests/AppServicesTests.swift
    - scripts/check_guards.sh

key-decisions:
  - "Recovery keeps the saved brightness when there is no foreground screen to write to, so the next scene-active call can still restore it"
  - "BedsideCoordinator.start gives back a leftover brightness before saving a new one, so a run after a kill never saves the dark screen as the value to restore"
  - "exit(_:) restores from an in-memory copy first and falls back to UserDefaults, so a cleared default cannot lose the brightness"
  - "Start Bedside Mode button uses .bordered with a moon.stars label (UI-SPEC) and the hint is both an accessibility hint and a visible footnote hidden from VoiceOver"

patterns-established:
  - "Bedside tests build AppServices.make(... bedsideEnvironment: .fake(screen:)) so no test touches the real screen"
  - "Test Rig structs that read main-actor properties must be marked @MainActor"

requirements-completed: [BED-01, BED-02]

duration: 22min
completed: 2026-12-20
status: complete
---

# Phase 2 Plan 01: Bedside Mode Tracer Summary

**Bedside Mode end to end: Start Bedside Mode on the Next Alarm card opens a pure black cover with a 96 pt dim red clock, swipe up (or the VoiceOver action) exits through one idempotent funnel that restores the exact brightness and auto-lock, and background or a killed run restores the screen too.**

## Performance

- **Duration:** about 22 min (start time was not recorded at launch, estimated from STATE.md and CI timestamps)
- **Tasks:** 3 of 3
- **Files:** 14 changed in code (9 created, 5 modified), 722 insertions
- **Commits:** 5 (measured from the ledger: `git rev-list --count b92cfc9..HEAD`)

## Accomplishments

- **Tracer path (Task 1):** `BedsideText` in BirdiCore, the `ScreenControlling` seam (`UIKitScreen` reads the foreground-active window scene, `FakeScreen` records calls), `BedsideSession` (enter saves brightness under `birdi.bedside.savedBrightness`, sets 0, disables auto-lock; `exit(_:)` restores exactly, no floor, re-enables auto-lock, removes the key, calls `onExit` once), `BedsideCoordinator`, `BedsideView`, `BedsideCover`, the card button and the `AppServices.bedside` wiring.
- **Scene phase and recovery (Task 2):** `.background` exits with `.background`; `.inactive` changes nothing so a call banner or Control Center does not end Bedside Mode; `.active` with no session and `recoverIfNeeded()` in the root `.task` restore a leftover saved brightness.
- **Guard 13 `no-uiscreen-main` (Task 3):** reports any non-comment line in `Birdi/**/*.swift` naming the deprecated main-screen accessor. Proven by adding a use to `ScreenControlling.swift` (output `GUARD FAILED: no-uiscreen-main: Birdi/Services/ScreenControlling.swift:64`), removing it, and seeing `guards OK`.

```yaml
coverage:
  - id: D1
    description: "BedsideText copy and clock accessibility label"
    requirement: BED-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideTextTests.swift (3 tests)"
        status: pass
    human_judgment: false
  - id: D2
    description: "Entering saves brightness, sets 0, disables auto-lock; every exit restores exactly through one idempotent funnel; refuses with no screen"
    requirement: BED-02
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideSessionTests.swift (4 tests, CI run 50608115935)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Background exits and restores, inactive keeps running, active and launch recover a killed run's brightness"
    requirement: BED-02
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift (7 tests) and AppServicesTests#testTheBedsideCoordinatorIsInstalledAndKeptAlive (CI run 50609352641)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Black cover with a very dim red clock, swipe up 40 pt exits, Start Bedside Mode button on the card"
    requirement: BED-01
    verification: []
    human_judgment: true
    rationale: "Look and feel on a real OLED (black level, clock dimness, swipe feel, brightness actually returning, auto-lock after exit) cannot be asserted by a simulator test; planned as a non-blocking device check at the end of the phase"
  - id: D5
    description: "Guard no-uiscreen-main"
    verification:
      - kind: other
        ref: "bash scripts/check_guards.sh (guards OK) and mutation run showing GUARD FAILED: no-uiscreen-main"
        status: pass
    human_judgment: false
```

## Task Commits

1. **Task 1 (tracer), RED:** `b04fa17` test(02-01): failing BedsideTextTests and BedsideSessionTests
2. **Task 1 (tracer), GREEN:** `a304a64` feat(02-01): Bedside Mode tracer from the Next Alarm card to a black screen and back
3. **Task 2, RED:** `a149fe0` test(02-01): coordinator and AppServices tests
4. **Task 2, GREEN:** `d67c3fe` feat(02-01): background exit, inactive keeps running, crash recovery
5. **Task 3:** `c5e3ab9` feat(02-01): add guard no-uiscreen-main

## TDD Gate Compliance

- **RED evidence (BirdiCore, valid):** the RED commit holds BedsideTextTests plus a placeholder `BedsideText` with empty strings, so the target tests fail on their assertions instead of at compile time. `bash scripts/swift-test-core.sh --filter BedsideText` exited 1 with 3 tests failing on `Expectation failed: (BedsideText.startButtonTitle -> "") == "Start Bedside Mode"` and the like. `gsd_run check tdd-red-evidence` returned `RED_EVIDENCE_OK` (target test: "the button and the exit action carry the documented words"). Semantic assessment: the target executed and failed on the planned assertion for the intended reason (no copy yet), not on a load or fixture fault.
- **GREEN:** `bash scripts/swift-test-core.sh` passed with 242 tests in 18 suites (239 before).
- **RED for the app tests (BedsideSessionTests, BedsideCoordinatorTests, the AppServices test): not machine-validated.** App code compiles only on the macOS CI runner, and the RED commits reference types that do not exist yet, so a RED run there would end as a compile failure (`build_failure`), which asserts nothing. The test commits precede the implementation commits and the tests were GREEN on CI after implementation (runs 50608115935 and 50609352641). This is the limit of the toolchain here, not a skipped step.
- No REFACTOR commit was needed.

## Tracer Gate

After Task 1 (`a304a64`) the automated verify passed (`swift-test-core.sh` 242 tests passed; `ci-verify.sh ci-macos.yml` success, run 50608115935), so the tracer was verified end to end before expansion. The tracer's `<human-check>` is marked "Not blocking" in the plan, `autonomous: true`, no `blocking-human` gate, and `human_verify_mode` is the default `end-of-phase`, so no checkpoint was raised; the on-device check stays on the end-of-phase list below.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Test rig not main-actor isolated**
- **Found during:** Task 2 (CI run 50608919457, exit 65)
- **Issue:** `BedsideCoordinatorTests.Rig` read `services.bedside` and `BedsideSession.savedBrightnessKey` from a nonisolated struct, a compile error under Swift 6.
- **Fix:** marked the `Rig` struct `@MainActor`, as the other coordinator test rigs are.
- **Files modified:** BirdiTests/BedsideCoordinatorTests.swift
- **Verification:** CI run 50609352641 passed.
- **Commit:** d67c3fe

### Judgment calls where the plan and UI-SPEC disagreed (no behavior risk)

**2. Card button style and hint:** the plan says "bordered-prominent button ... with the startButtonHint footnote"; UI-SPEC says `.buttonStyle(.bordered)`, a `moon.stars` label, and treats the hint as an accessibility hint. Used `.bordered` plus `moon.stars` (so it does not compete with the prominent I'm Up button), set `.accessibilityHint`, and also showed the hint as a visible footnote hidden from VoiceOver to avoid reading it twice. The ring-off disabled state and its hint line belong to a later plan. Commit a304a64.

**3. Extra safety beyond the plan text:** `recoverSavedBrightness` keeps the key when there is no foreground screen (so a later active scene can still restore), `BedsideCoordinator.start` restores a leftover value before saving a new one, and `BedsideView` fades its content in over 0.6 s per UI-SPEC. All covered by the threat register mitigation T-02-01.

**Total deviations:** 1 auto-fixed (1 bug), 2 judgment calls. **Impact:** none on scope.

## Issues Encountered

- No local Swift toolchain for app code (CI is the only compiler): one CI iteration failed on the test rig isolation above, the second passed.
- `.planning/STATE.md` carried an uncommitted change from the orchestrator before this plan started; it was left out of the task commits and is committed with the close-out below.

## Known Stubs

None. `BedsideView` shows only the clock by design; the peek, drift, sunrise wash and I'm Up capsule are later plans, not stubs of this one. The `session` passed to `BedsideView` is read for `services` (calendar) only.

## Threat Flags

None. No new network, auth or file surface. The only new device-wide state is brightness and the idle timer, covered by T-02-01 and T-02-02 (both mitigated: single idempotent funnel plus persisted recovery key; `.background` exit).

## User Setup Required

None.

## On-device checks still to do (end of phase, user's choice of build)

1. Tap Start Bedside Mode: black screen, dim red clock, hours and minutes only.
2. Swipe up: old brightness back, phone auto-locks after the usual delay.
3. In Bedside Mode pull down Control Center and close it (Bedside stays), then go Home (brightness comes back).
4. Kill Birdi while Bedside Mode is on, relaunch: brightness restored.

## Next Phase Readiness

Plan 02-02 and later can extend `BedsideEnvironment` (add `light`, `audio`, `battery` with defaults), `BedsideExitReason` and `BedsideRoute` (`.activeAlarm`, plan 02-08). `BedsideSession.services` is available for reading the alarm, clock and library. Not done here and left to later plans: the entry gates (battery, unplugged, low volume), the ring-off disabled state of the card button, the no-slide cover presentation, the clock drift and peek.

## Self-Check: PASSED

All 9 created source and test files exist; all 5 commits are ancestors of HEAD; `bash scripts/check_guards.sh` prints `guards OK`; `bash scripts/swift-test-core.sh` passes 242 tests; `bash scripts/ci-verify.sh ci-macos.yml` succeeded on the final tree (run 50609352641); every task's acceptance greps passed.

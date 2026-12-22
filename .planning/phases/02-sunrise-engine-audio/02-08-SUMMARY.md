---
phase: 02-sunrise-engine-audio
plan: 08
subsystem: active-alarm
tags: [alarmkit, active-alarm, slide-to-wake, swiftui, accessibility, fullscreencover, xctest, swift-testing]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideCoordinator, BedsideRoute, BedsideCover, BedsideSession.exit (02-01); RingTracker, handleLive, ringingAlarmID and bedsideTargetID (02-05); the sunrise that ends on #FFEDDE (02-07)"
  - phase: 01-alarm-foundation
    provides: "AlarmEngine seam, AlarmScheduler.resyncAll, WakeUpPromptCoordinator, PreviewsAndTestsView and guard 12"
provides:
  - "ActiveAlarmText (label, timeParts, slideTitle), ActiveAlarmTime and SlideToWakeMath (BirdiCore)"
  - "AlarmEngine.stop(id:) with AlarmKitEngine and FakeAlarmEngine (stoppedIDs) conformers"
  - "BedsideRoute.activeAlarm(ActiveAlarmInfo), BedsideCoordinator.slideToWake() and coverDismissed()"
  - "ActiveAlarmView(label:fireDate:onSlideToWake:) with the reserved challenge slot, and SlideToWake(onComplete:)"
  - "WakeUpPromptCoordinator.coverBlocked and setCoverBlocked(_:)"
  - "Previews and tests row: Show the Active Alarm screen"
affects: [02-09-audio-engine, 02-10-bedside-exits, phase-03-heavy-sleeper]

requirements-completed: [ACT-04, BED-02]

actuals:
  tokens: 13383
  tasks: 3
  commits: 7

commits: 7
plan_head_before: 754404742846d764c13c61a32a0a7c272655fdf5
plan_head_after: dfdc64b3ae57007062325c9ad681a4d3110ddf0b

tech-stack:
  added: []
  patterns:
    - "One fullScreenCover with a constant item identity; the content switches on the coordinator's route, so routes swap in place"
    - "One private setRoute(_:) is the only assignment of the route, so the prompt-blocking side effect cannot be missed"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/ActiveAlarm.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ActiveAlarmTests.swift
    - Birdi/Views/Bedside/ActiveAlarmView.swift
    - Birdi/Views/Bedside/SlideToWake.swift
  modified:
    - Birdi/Services/AlarmEngine.swift
    - Birdi/Services/AlarmKitEngine.swift
    - Birdi/Services/BedsideCoordinator.swift
    - Birdi/Services/WakeUpPromptCoordinator.swift
    - Birdi/Views/Bedside/BedsideCover.swift
    - Birdi/Views/Diagnostics/PreviewsAndTestsView.swift
    - BirdiTests/BedsideCoordinatorTests.swift
    - BirdiTests/WakeUpPromptCoordinatorTests.swift

key-decisions:
  - "The Bedside cover keeps one constant item identity instead of using the route's id, so Bedside Mode and the Active Alarm crossfade in place with no dismiss and re-present gap"
  - "When a ring ends and the Bedside session is still running (another alarm rang during it), the route goes back to .bedside instead of nil"
  - "A system dismissal of the cover goes through coverDismissed(), which ends Bedside Mode and also clears an Active Alarm route"
  - "ActiveAlarmView formats the time with the SwiftUI environment calendar and locale, so its initializer stays plain values and the preview needs nothing real"

patterns-established:
  - "Tests that need a Wake-Up Check follow-up alarm must give the rig an authorized FakeWakeUpCheckNotifier and call refreshAuthorization(), or the follow-up is never scheduled"

duration: 52min
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 08: Active Alarm and Slide to Wake Summary

**A Birdi alarm ringing while Birdi is open now opens a full-screen Active Alarm view (label, large time, Slide to Wake) in the Bedside cover or on its own; sliding stops the alarm through AlarmKit and gives the screen back, a banner or Lock Screen stop closes it the same way, and the "Are you up?" prompt waits until it is gone.**

## Performance

- **Duration:** about 52 min (10:02 to 10:54 UTC), including one stop and resume. Most of it was waiting on macOS CI, the only compiler for app code.
- **Tasks:** 3 of 3
- **Files:** 12 changed (4 created, 8 modified), 877 insertions and 23 deletions
- **Commits:** 7 (measured from the ledger: `git rev-list --count 7544047..dfdc64b`)

## Accomplishments

- **Tracer (Task 1):** `ActiveAlarmText` and `SlideToWakeMath` in BirdiCore, `AlarmEngine.stop(id:)`, `BedsideRoute.activeAlarm`, `slideToWake()`, `ActiveAlarmView` and `SlideToWake`. Slide to Wake completes at 85 percent of the knob's travel, only for a mostly horizontal drag; anything short springs back and stops nothing (T-02-19). It only ever stops the AlarmKit id carried in the current route (T-02-20).
- **Ring end and prompt (Task 2):** the view follows AlarmKit's ring whoever stops it, appears without Bedside Mode and for a Wake-Up Check follow-up, and `coverBlocked` holds the "Are you up?" prompt back while any cover shows (T-02-21). The rule is evaluated again when the cover closes, so a check whose follow-up rang underneath is not shown late.
- **Accessibility and preview (Task 3):** Slide to Wake is one button that a double tap completes, the label and time read as one heading, and Previews and tests shows the real view with a Slide to Wake that only closes it. Guard 12 passes, and adding `services.engine` to that file makes it fail as expected.

```yaml
coverage:
  - id: D1
    description: "Active Alarm label and time parts (12 and 24 hour locales) and the slide math including the 85 percent threshold"
    requirement: ACT-04
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ActiveAlarmTests.swift (9 tests; swift-test-core 298 passed)"
        status: pass
    human_judgment: false
  - id: D2
    description: "A ringing Bedside alarm opens the Active Alarm route; slideToWake() stops it, ends Bedside Mode and restores brightness and auto-lock"
    requirement: BED-02
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift#testARingingBedsideAlarmOpensTheActiveAlarmAndSlideToWakeStopsItAndGivesTheScreenBack (CI run 51037643920)"
        status: pass
    human_judgment: false
  - id: D3
    description: "A stop from outside Birdi closes the view; it opens without Bedside Mode and for a follow-up alarm; another alarm's ring ending returns to the Bedside screen"
    requirement: ACT-04
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideCoordinatorTests.swift (21 tests in the file; 365 app tests, CI run 51037643920)"
        status: pass
    human_judgment: false
  - id: D4
    description: "The Are you up? prompt waits for the Bedside or Active Alarm cover and appears after it closes"
    verification:
      - kind: unit
        ref: "BirdiTests/WakeUpPromptCoordinatorTests.swift (3 new tests) and BedsideCoordinatorTests.swift#testTheAreYouUpPromptWaitsWhileAnyCoverIsShowing (CI run 51037643920)"
        status: pass
    human_judgment: false
  - id: D5
    description: "Active Alarm layout, the drag feel, the haptic, the crossfade from the sunrise, VoiceOver double tap, and a real AlarmKit stop"
    requirement: ACT-04
    verification: []
    human_judgment: true
    rationale: "No unit test renders the view, drives a gesture or talks to the real AlarmManager; CI proves it compiles and the coordinator logic holds. The plan marks these checks non-blocking."
```

## Task Commits

1. **Task 1 (tracer), RED:** `ae5dd2b` test(02-08) failing tests for the text, slide math and Slide to Wake flow
2. **Task 1 (tracer), GREEN:** `632cd26` feat(02-08) show the Active Alarm and stop it with Slide to Wake
3. **Task 2, tests:** `06a8692` test(02-08) ring end, foreground rings, prompt waits
4. **Task 2, GREEN:** `e78478e` feat(02-08) hold the prompt while a cover shows
5. **Task 3:** `924fb16` feat(02-08) VoiceOver and the preview row
6. **Fix, test:** `c013b70` test(02-08) another alarm's ring ending during Bedside Mode
7. **Fix:** `dfdc64b` fix(02-08) bring the Bedside screen back

## TDD Gate Compliance

- **BirdiCore RED (valid):** `ae5dd2b` holds the tests plus placeholders; `swift-test-core.sh --filter "ActiveAlarm|SlideToWake"` failed on the assertions (9 tests, 23 issues), for example `ActiveAlarmText.label(nil)` returning "placeholder". GREEN: 298 tests passed.
- **App tests RED: not machine-validated.** App code compiles only on macOS CI, and the RED commits name members that did not exist yet, so a RED run would only have been a compile failure.
- **Some Task 2 tests were written after the code they cover:** the ring-end, foreground and follow-up tests exercise behavior Task 1 already had (see deviation 1). The `coverBlocked` tests preceded their implementation.
- **The fix test (`c013b70`) was not run red on CI.** It waits for the route to become `.bedside`, which the old code (route nil) could not satisfy; that is reasoned, not observed.
- CI runs: 51029698620 success (Task 1); 51032972137 failure (Task 2, one test fixture, deviation 3); 51035516720 success (Tasks 2 and 3 together, `e78478e` was not verified on its own); 51037643920 success (final tree, 365 app tests).
- No REFACTOR commit.

## Tracer Gate

After `632cd26` the automated verify had passed on that tree (`swift-test-core.sh` 298 tests; CI run 51029698620), so the tracer was verified end to end before expansion. Its `<human-check>` is marked non-blocking, `human_verify_mode` is the default `end-of-phase` and there is no `blocking-human` gate, so no checkpoint was raised.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Ring-end route clearing moved into Task 1**
- **Issue:** opening the Active Alarm on `.began` (Task 1) without clearing it on `.ended` (planned for Task 2) left a stuck route and broke the 02-05 ring-stop test.
- **Fix:** the `.ended` clearing shipped with the tracer.
- **Commit:** `632cd26`

**2. [Rule 1 - Bug] Bedside session stranded with no screen**
- **Found during:** review of the diff after Task 3
- **Issue:** if an alarm other than the Bedside target rang during Bedside Mode (for example an earlier alarm's Wake-Up Check follow-up) and was stopped from the banner, the route went to nil while the session stayed active: a dimmed phone that could not auto-lock, with no cover.
- **Fix:** the route returns to `.bedside` while a session is running.
- **Commits:** `c013b70`, `dfdc64b`

**3. [Rule 1 - Bug] Wake-up check test fixture**
- **Issue:** the new follow-up test found no scheduled follow-up (CI run 51032972137): the rig's notifier was not authorized. Its expected time was also first written as 5 minutes after the ring; the follow-up alarm rings at 6.
- **Fix:** the rig takes an optional notifier; the test authorizes it and expects 6 minutes.
- **Commit:** `e78478e`

### Judgment calls

**4. Cover identity.** The plan says the route change swaps content through a new item id. A changing id can make SwiftUI dismiss and present again, which would blank the screen at the alarm time, so the cover has a constant identity and crossfades its content over 0.3 s. `BedsideRoute.id` is still as planned.

**5. `setRoute(_:)` instead of `didSet`** on `route`, to avoid relying on property observers under `@Observable`.

**6. Small additions:** `coverDismissed()`; a "Preview only" strip and a section header and footer on the preview; a VoiceOver hint "Stops the alarm."

**7. Heading group.** The plan's "label and time read as one heading group" was followed; the UI-SPEC line says label, time and control are separate readable elements.

**Total deviations:** 3 auto-fixed, 4 judgment calls. **Impact:** none on scope.

## Issues Encountered

- **Known limitation, two alarms ringing at the same moment:** the view shows one of them. Slide to Wake stops only that one and closes the view; the other keeps ringing with AlarmKit's own alert and Stop button, and Birdi does not open a second view for it. Not changed here; worth deciding before Phase 3 puts challenges in front of Slide to Wake.
- `AlarmKitEngine.stop` ignores a thrown error, like `cancel`. If AlarmKit refused the stop, the view would close while the system alert stayed.
- The executor was stopped once mid-task and resumed; the CI run already in flight matched the working tree and its result was used.

## Known Stubs

None. The empty challenge slot is the space D-11 reserves for Phase 3.

## Threat Flags

None. No new network, auth or file surface.

## User Setup Required

None.

## On-device checks still to do (end of phase, non-blocking)

1. Bedside Mode on an alarm 2 minutes out: at the ring the sunrise crossfades into the Active Alarm under AlarmKit's banner, with no black gap.
2. Slide to Wake stops the ring and the old brightness returns; a short or vertical drag springs back.
3. With Birdi open and no Bedside Mode, let an alarm ring, then tap Stop on the banner: the view closes.
4. With a Wake-Up Check alarm, confirm the "Are you up?" prompt appears only after the Active Alarm closes.
5. Settings, Diagnostics, Previews and tests, Show the Active Alarm screen: with VoiceOver on, double tap Slide to Wake closes it. Check large text and iPad landscape scroll to the control.

## Next Phase Readiness

Ready for 02-09 and 02-10. 02-09 hooks `.began` in `handleLive` (next to `showActiveAlarm`) to stop its audio. 02-10 should note that the session keeps running under an Active Alarm, and that `.alarmChanged` or low battery ending the session leaves an Active Alarm route in place. Phase 3 puts challenges in the slot in `ActiveAlarmView` before `SlideToWake`, and needs to cover the VoiceOver action too, since it completes the control directly.

## Self-Check: PASSED

The four created files exist; all 7 commits are ancestors of HEAD; `check_guards.sh` prints `guards OK`; `swift-test-core.sh` passed 298 tests; `ci-verify.sh ci-macos.yml` succeeded on the final tree (run 51037643920); acceptance greps: `func stop(id: UUID) async` 2, `AlarmManager.shared.stop` 1, `case activeAlarm` 1, `@Test` in ActiveAlarmTests 9, `sensoryFeedback` 1, `Phase 3` 1, `coverBlocked` 4, `setCoverBlocked` 1, prompt tests 33, coordinator tests 21, preview row 1, `accessibilityAction` 1.

---
phase: 01-core-alarm-engine-local-data
plan: 18
subsystem: wake-up-check-prompt
tags: [swiftui, fullscreencover, observation, mainactor, swift-testing, xctest, macos-ci, birdicore]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "WakeUpCheckCoordinator.confirm, WakeUpCheckPayload, AppDelegate and the I'm up category (01-14); HandledOccurrences, ScheduledOccurrence and the check retention rule (01-03, 01-11); the completion-handler delegate seam and guard 8 (01-17); the TimeZoneChangeCoordinator coordinator shape (01-17); the two Home sheets (01-12, 01-13)"
provides:
  - "BirdiCore activeWakeUpChecks: the one rule for which Wake-Up Checks are waiting for an answer, Linux-tested"
  - "BirdiCore nextWakeUpCheckStart: the next notification time still ahead, from the same entries, alarms and answers as the rule"
  - "BirdiCore WakeUpPromptText: the prompt copy and the two button titles, Linux-tested"
  - "WakeUpPromptCoordinator: one evaluate() that is the only place the prompt is set; I'm up, Not yet, foreground session memory, an end timer and a start timer"
  - "AppDelegate: the default tap re-runs the rule and confirms nothing; IM_UP stays a direct confirm"
  - "WakeUpPromptView and one fullScreenCover on the root NavigationStack, above both Home sheets"
  - "CHK-02 wording at 60 seconds with the prompt, in REQUIREMENTS, ROADMAP, the blueprint and the intel constraints"

affects: [01-16]

estimate:
  tokens: 60000
  raw_tokens: 60000
  tasks: 3
  confidence: low
actuals:
  tokens: 19561
  tasks: 3
  commits: 9
plan_head_before: 3767a31916e356a049d5d32cca2d7fe6a06af620
plan_head_after: 5dca8dc44f5dafa856ccee4ee9012670edb48c9c

tech-stack:
  added: []
  patterns:
    - "One pure BirdiCore rule decides whether a prompt exists; the app keeps no pending state for a tap, so every route (notification tap, cold launch, opening by hand) ends in the same evaluate()"
    - "A main-actor coordinator takes an injected sleeper, so its timers are tested by parking and releasing a continuation, never by waiting in real time"
    - "One cover on the app root above the Home sheets; Home only reports whether its sheets are open"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/WakeUpPrompt.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/WakeUpPromptTests.swift
    - Birdi/Services/WakeUpPromptCoordinator.swift
    - BirdiTests/WakeUpPromptCoordinatorTests.swift
    - Birdi/Views/Home/WakeUpPromptView.swift
  modified:
    - Birdi/App/AppServices.swift
    - Birdi/App/AppDelegate.swift
    - Birdi/App/BirdiApp.swift
    - Birdi/Views/Home/AlarmsHomeView.swift
    - BirdiTests/NotificationDelegateTests.swift
    - .planning/REQUIREMENTS.md
    - .planning/ROADMAP.md
    - docs/BIRDI_BLUEPRINT.md
    - .planning/intel/constraints.md

key-decisions:
  - "The prompt exists if and only if activeWakeUpChecks lists a check the user has not set aside; nothing else decides, and a notification tap keeps no state"
  - "The window starts at the notification time (follow-up time minus WakeUpCheckTiming.alarmOffsetSeconds) and ends at the follow-up time. The notification time is the start so nobody can answer before Birdi has asked. Widening the window to start when the alarm rang is a one-comparison change in activeWakeUpChecks (drop the notifyAt <= now guard) and its tests, if the user asks"
  - "The default tap no longer confirms; the notification's I'm up button stays a direct confirm shortcut"
  - "Not yet cancels nothing and writes nothing; it sets every active check aside until Birdi has been in the background, or until a new tap on that check's notification"
  - "A start timer, added by orchestrator and user direction, opens the prompt at the next notification time while Birdi is already open, and an end timer closes it at the follow-up time; both only call evaluate()"
  - "A tap on a notification shows that check when it is active even if another prompt is showing (evaluate(preferring:), used for that call only)"
  - "The cover is on the root NavigationStack, never on AlarmsHomeView, and waits while a Home sheet is open"

patterns-established:
  - "Test sleeper: a main-actor gate that records the requested wait and parks until the test releases it"

requirements-completed: [CHK-02]

coverage:
  - id: D1
    description: "BirdiCore rule: a check is active from its notification time (inclusive) until its follow-up rings, only while the alarm has the check on, the original ring has passed and the occurrence has no answer; ordered soonest follow-up then alarm ID, one per occurrence; a one-time alarm that switched itself off still counts"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/WakeUpPromptTests.swift (27 tests; swift-test-core.sh 204 tests passed on Linux, and macOS CI run 50408820158)"
        status: pass
    human_judgment: false
  - id: D2
    description: "The prompt text: label trimmed or 'Your alarm', ring and follow-up times in the calendar's zone and the given locale, fixed title and button titles, no em dash"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "WakeUpPromptTests.swift#theLabelIsUsedAndTrimmed and 5 more"
        status: pass
    human_judgment: false
  - id: D3
    description: "Opening Birdi in the window (scene active, or a tap while open, or a cold launch with either) shows one prompt from the one rule; I'm up on it goes through the unchanged confirm (cancels the follow-up once, records the pass once, removes the notification, no reschedule); a pass that follows another confirmation closes it"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "BirdiTests/WakeUpPromptCoordinatorTests.swift (29 tests) (macOS CI run 50408820158)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Not yet cancels nothing and loops never; a foreground session remembers it; background and a new tap bring it back; several checks resolve in order; the end timer closes a prompt at the follow-up time; the start timer opens one when Birdi is already open; the cover waits for a Home sheet"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "WakeUpPromptCoordinatorTests.swift#testNotYet... , #testTheEndTimer..., #testTheStartTimer..., #testAHomeSheet... (run 50408820158)"
        status: pass
    human_judgment: false
  - id: D5
    description: "The default tap shows the prompt and confirms nothing, a stale tap shows nothing, and the delegate still calls UIKit's completion once, on the main thread, on every path including the new one; IM_UP still confirms"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "BirdiTests/NotificationDelegateTests.swift#testTheDefaultTapShowsThePromptConfirmsNothingAndCompletesOnceOnTheMainThread and 8 more (run 50408820158); bash scripts/check_guards.sh guard 8"
        status: pass
    human_judgment: true
    rationale: "No test can call the two real delegate methods. That a tap on the real notification opens the prompt and does not crash is proven only on a device."
  - id: D6
    description: "The full-screen 'Are you up?' view, the single cover on the app root and the Home sheet report look right and behave: it appears over Home, over a just-closed sheet and after a cold launch from a tap, scales to the largest text size, reads with VoiceOver, and the alarm alert shows above it"
    requirement: CHK-02
    verification: []
    human_judgment: true
    rationale: "No UI test target exists. CI compiled these views and ran the logic behind them; nothing rendered or tapped a SwiftUI view."

duration: about 60 min wall clock (three macOS CI runs of 6 to 8 min each)
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 18: The "Are you up?" prompt Summary

**One tested BirdiCore rule now decides a full-screen "Are you up?" prompt: tapping the notification body, or opening Birdi while a Wake-Up Check is waiting, shows it, "I'm up" cancels the follow-up exactly like the notification button, "Not yet" leaves the alarm to ring, and two timers keep it in step with the clock while Birdi stays open.**

## Performance

- **Duration:** about 60 min wall clock. The start time was not recorded at launch, so this is estimated from the first CI run (about 22:58 UTC) and the end (23:28 UTC).
- **Completed:** 2026-12-18T23:28:00Z
- **Tasks:** 3 (1 tracer, 2 auto), plus the coordinator's docs request
- **Files:** 5 created, 9 modified (14 files in the diff)
- **CI:** three macOS runs in snapshot mode. Run 50405624204 failed on one test assertion (the app compiled). Run 50407029240 failed on one test (a test-design error). Run 50408820158 is green on the final tree. Linux: `bash scripts/swift-test-core.sh` passes 204 tests, `bash scripts/check_guards.sh` prints `guards OK`.

## Accomplishments

- **The rule (BirdiCore, Linux-tested).** `activeWakeUpChecks(entries:specs:handled:now:)` lists a check when it is a stored check entry, its alarm has the check on (the alarm's own switch is not needed), the original ring has passed, `notifyAt <= now < followUpAt`, and the occurrence has no recorded answer. `notifyAt` is the follow-up time minus `WakeUpCheckTiming.alarmOffsetSeconds`, not a hard-coded 60. Soonest follow-up first, then alarm ID, one per occurrence. `WakeUpPromptText.make` words the prompt.
- **One coordinator, one function.** `WakeUpPromptCoordinator.evaluate()` is the only place `current` is set. It runs on a scene becoming active (a cold launch included, no pending state), at the end of every scheduler pass (`afterResync`), on a notification tap, on both timers, and after "I'm up" and "Not yet". It never awaits and never calls `resyncAll`.
- **"I'm up" is not a second implementation.** `confirmCurrent()` calls `WakeUpCheckCoordinator.confirm`, the path the notification button uses, so T-01-26 holds unchanged. A second simultaneous call does nothing.
- **The tap.** The delegate's default action calls `wakeUpPrompts.notificationTapped(payload)` and confirms nothing. The `IM_UP` action button still confirms directly. `deliver`, `presentationOptions` and the completion path are not changed; guard 8 still passes.
- **"Not yet"** cancels nothing and writes no record. It sets every active check aside for the foreground session; the background clears that, and so does a new tap on that check's notification.
- **Two timers** through an injected sleeper: the end timer closes the prompt at the follow-up time, the start timer opens it at the next notification time.
- **The view.** `WakeUpPromptView` (title, ring line, follow-up line, a prominent "I'm up", a bordered "Not yet", in a ScrollView) and one `.fullScreenCover` on the root `NavigationStack`, driven by a `@State` flag switched on after the view exists. Home only reports whether its editor or Settings sheet is open, and the cover waits for it.
- **Docs.** CHK-02 in REQUIREMENTS and success criterion 2 in ROADMAP say 60 seconds and describe the prompt.

## Task Commits

1. **Task 1 (tracer): opening Birdi in the window shows the prompt, and "I'm up" cancels the follow-up**
   - `71aa0ce` test: BirdiCore rule and text tests (red observed: the suite failed to compile on the missing symbols), coordinator tests
   - `24f7653` feat: `WakeUpPrompt.swift`, `WakeUpPromptCoordinator` (Task 1 scope), `AppServices` wiring
2. **Task 2: the tap re-evaluates, Not yet, session memory, several checks, expiry, the Home sheet report**
   - `8912180` test: coordinator tests and the delegate tests
   - `d0e01e6` feat: coordinator additions (tap, Not yet, timers) and `AppDelegate.handle`
3. **Task 3: the full-screen view, the root cover, the Home sheet report, the wording**
   - `544ef0a` feat: `WakeUpPromptView`, `BirdiApp`, `AlarmsHomeView`
   - `1036018` docs: REQUIREMENTS and ROADMAP
4. **Coordinator request (user reversed item 5)**
   - `0de0c6d` docs: the blueprint and the intel constraints
5. **CI fixes**
   - `4d42230` fix: the tracer test asserted too much
   - `5dca8dc` fix: the stale-tap test had another check active

**Plan metadata:** the `docs(01-18)` commit that adds this file, STATE.md and ROADMAP.md.

## Decisions Made

See `key-decisions`. In plain terms: the rule is the only judge, the window is the 60 seconds between the notification and the follow-up alarm, and "I'm up" on the prompt is the same code as "I'm up" on the notification.

Widening the window: the in-app prompt exists only between the notification time and the follow-up alarm, so a person who opens Birdi earlier or later sees nothing. If that is too narrow, drop the `notifyAt <= now` condition in `activeWakeUpChecks` (and its test); the window then starts when the alarm rang. That is a one-comparison change, and it is not made here.

## Deviations from Plan

### By orchestrator and user direction

**1. [Orchestrator addition] A start timer**
- **Plan said:** an expiry timer closes the prompt at the follow-up time; nothing opens it at the start of the window while Birdi is already in the foreground (named as an open question).
- **Done:** a start timer through the same injected sleeper, scheduled to the next window boundary. A new pure function `nextWakeUpCheckStart` in `WakeUpPrompt.swift` (Linux-tested, 4 tests) supplies the boundary, built on the same private helper as `activeWakeUpChecks` so the two cannot disagree. `evaluate()` keeps exactly one timer armed: the end timer while a prompt shows, otherwise the start timer. Tests: `testTheStartTimerOpensThePromptWhileBirdiIsAlreadyOpen`, `testTheStartTimerShowsNothingForACheckThatWasAnsweredMeanwhile`.
- **Files:** `WakeUpPrompt.swift`, `WakeUpPromptCoordinator.swift`, both test files. **Commits:** `24f7653`, `d0e01e6`, `71aa0ce`, `8912180`.

**2. [User reversal of an earlier instruction] The two stale 30 second mentions were edited**
- **Source:** the coordinator relayed the user's decision. The plan and the first brief said to leave `docs/BIRDI_BLUEPRINT.md` and `.planning/intel/constraints.md` alone and list them.
- **Done:** `docs/BIRDI_BLUEPRINT.md` line 174 and `.planning/intel/constraints.md` line 43 now say "pre-scheduled 60 seconds later". Nothing else in either file changed. A grep of both files for `30 seconds`, `30 s`, `30-second`, `5:30` and `330` found no other statement of the follow-up offset (the other "30" hits are the Heavy Sleeper 30 minute cap and sunrise durations, which are unrelated).
- **Commit:** `0de0c6d`.

### Auto-fixed Issues

**3. [Rule 1 - Bug] The tracer test asserted that the notifier held no notifications**
- **Found during:** Task 1 CI (run 50405624204; the app and 28 other tests passed).
- **Issue:** a weekday alarm also has checks, and notifications, for later days, so `notifications.isEmpty` was wrong. The product behavior was correct.
- **Fix:** assert that this check's notification id is gone. **Commit:** `4d42230`.

**4. [Rule 1 - Bug] The stale-tap test had a real active check running beside the stale payloads**
- **Found during:** the combined CI run 50407029240.
- **Issue:** by the plan's own design ("one rule, nothing remembers a tap") a stale tap shows whatever the rule lists, so with the real check active the prompt correctly showed. The test, not the code, was wrong.
- **Fix:** the stale cases now run with the real check answered; the follow-up-rang case is its own test; and a new test pins that a stale tap shows a check that really is active. **Commit:** `5dca8dc`.

### Smaller departures

- **`evaluate(preferring:)`.** The plan's behavior line says a cold launch tap on the second of two checks shows the second one, but plain "keep the current, else the first not set aside" would show the first. A tap now passes the tapped reference to `evaluate` for that one call, so the tapped check wins when it is active. Nothing is stored. A tap on a check that is not active does nothing extra.
- **`notYet` through `evaluate`.** `notYet()` adds every active check (and the one showing) to the set-aside list and then calls `evaluate()`, rather than writing `current` itself, so `evaluate` stays the only writer.
- **`AppServices.make` order.** The prompt coordinator is created before `afterResync` is set (the closure captures it) instead of after `timeZoneChanges`. Nothing else moved.
- **Doc comment on the delegate's `didReceive` method** was changed (it said the tap confirms). The plan said not to touch those comments; the old text had become false. No code in either delegate method changed.
- **CI per task.** Tasks 2 and 3 were verified in one combined CI run instead of one each. The plan said a run after each task; the first run covered Task 1, and the app target built in every run.
- **TDD red step.** Observed for the BirdiCore rule (the suite failed to compile on the missing symbols, and one logic error in a test of mine was found on the first green run). The app tests could not be run red locally (no Xcode); the test commits precede the feature commits.

**Total deviations:** 2 by direction, 2 auto-fixed (both Rule 1, both test errors), and the smaller departures above.
**Impact on plan:** no scope creep beyond the two directed changes. No scheduling rule, asset, icon, tone or delay option changed.

## Issues Encountered

- No Swift compiler on this machine; the two failing CI runs above are how the test errors were found. Both CI failures were in tests, and the app target compiled on the first push.
- `ci-verify.sh` snapshots the whole working tree at the start, so work on the next task was held until after the snapshot of the previous one.

## Constraints Held

- No push to main and no deploy: only `scripts/ci-verify.sh ci-macos.yml` in snapshot mode (runs 50405624204, 50407029240 failed on tests; 50408820158 green).
- No asset, tone or app icon change (`git diff --name-only 3767a31..HEAD -- Birdi/Resources` is empty). `tmp-images/` and `feedback/` were not read, copied or staged. Plan 01-16 and its files were not touched, and FND-07 and 01-16 are not marked complete.
- Crash fix intact (T-01-34): the delegate methods stay the completion-handler forms, the completion is called once on the main thread on every path, guard 8 passes, and no async delegate declaration was added.
- D-08 and D-07 untouched: neither the tap nor the prompt asks for notification permission, and the delay options and the 60 second offset are not changed.

## Human checks pending (the user, on a build the user chooses to deploy)

Wake-Up Check on, notifications allowed.

1. Tap the "Are you up?" notification body with Birdi closed, again with Birdi in the background, and again with Birdi open on Home: no crash, the full-screen prompt appears, nothing is confirmed until "I'm up" is pressed, and "I'm up" keeps the follow-up alarm quiet.
2. Clear the notification, then open Birdi within the 60 seconds before the follow-up rings: the prompt appears. "Not yet" closes it and the follow-up still rings; leaving Birdi and coming back before it rings shows the prompt again, but a second look in the same visit does not.
3. Open Birdi after the follow-up has rung: no prompt.
4. With a Sleep Focus hiding the notification, unlock and open Birdi in the window: the prompt appears.
5. Keep Birdi open on Home with no tap when the notification comes due: the prompt should open by itself (the start timer).
6. With the alarm editor or Settings open when the window starts: the prompt appears after the sheet closes, and an unsaved edit is not lost.
7. Look at the prompt at the largest text size and with VoiceOver, and check that the time zone banner is visible after the prompt closes.
8. Check that the alarm alert and its Stop button appear above the prompt when the follow-up rings while the prompt is open.

Record the results in `01-SPIKE.md` ("Daily-use checks"). The open 01-17 device checks (notification tap crash, time zone notice) are not replaced by these.

## Not Verified

- **No SwiftUI view has been rendered or tapped** (no UI tests). CI compiled the cover, the prompt view and the Home sheet report and ran the logic behind them. Not proven: the layout and the largest Dynamic Type sizes, VoiceOver, the `@State` flag pattern that switches the cover on after the view exists, `onChange(of:initial:)` on the locals this plan reads, and that one `fullScreenCover` on the root `NavigationStack` presents above a Home sheet that was closed a moment ago. The "system dismissal counts as Not yet" handler is written but cannot be driven (a full-screen cover has no swipe dismissal).
- **Cold launch from a tap.** The design needs no pending state, but that the scene reaches active, and the cover modifier's `initial: true` call runs, after the services exist and in time to show the prompt, is shown only by tests that call the same functions directly. The order of the delegate call and the first scene-active transition on a real cold start is unproven.
- **`onChange(of: scenePhase, initial: true)` on the app root** is assumed to deliver an active phase at launch. If it does not, a manual cold open inside the 60 seconds shows nothing until the next evaluation (a tap, a pass, the start timer).
- **The timers on a real device.** They are tested with a sleeper the test controls. Real `Task.sleep` is paused while the device sleeps and while Birdi is suspended, so the prompt can open or close late; the scene-active evaluation covers coming back to the app.
- **The alarm alert over the cover.** That AlarmKit's alert and Stop button appear above the full-screen cover when the follow-up rings while the prompt is open is assumed, not seen. "Not yet" and the end timer are the mitigations (T-01-39).
- **The 60 second window is short.** See Decisions Made for the one-comparison way to widen it.
- **A failed notification add** leaves a stale check entry until the next pass (01-14), so the rule can list a check whose follow-up alarm was cancelled and whose notification never existed. "I'm up" on it is harmless.
- **The `IM_UP` button** stays a direct confirm; that it completes without a crash on a cold launch is still untested from 01-17.
- **The editor and Settings sheets coexisting** (two `.sheet` modifiers on Home) was never checked on a device (01-13). This plan adds a cover above them and changes neither.
- **Test-count reading:** the green CI run's step output shows the pass, not the executed count; the earlier failed run of the same tree minus one test executed 220 app tests.
- Nothing app-side was built or run locally (Linux, no Xcode).

## Known Stubs

None.

## Threat Flags

None beyond the plan's register. T-01-38 (mitigated: a tap confirms nothing and keeps no state; confirm is unchanged), T-01-39 (mitigated: "Not yet" always present, the prompt closes by itself, the cover waits for a sheet; the alarm alert above the cover is unproven), T-01-40 (mitigated: the Linux tests pin both window boundaries and that the offset comes from `WakeUpCheckTiming`), T-01-41 (mitigated: set-aside checks last for the foreground session, the delegate completion path and guard 8 are unchanged), T-01-42 accepted, T-01-SC no installs.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Ready for a TestFlight deploy by the orchestrator, then the human checks above.
- Plan 01-16 (the AlarmKit spike record) still waits for the device re-check and was not touched.

## Self-Check: PASSED

- All 5 created files exist on disk and the 9 commits are on `gsd/phase-01` (checked with `git merge-base --is-ancestor` below).
- Acceptance greps: `func activeWakeUpChecks` 1, `@Test` 27 (>= 14), `func evaluate` 1, `wakeUpPrompts` in AppServices 2 and in the delegate tests 8, `func test` in the coordinator tests 29 (>= 22), `notificationTapped` in AppDelegate 2, `func notYet` 1, `snoozed` 8, `fullScreenCover` 1, `confirmCurrent` 1, `notYet` 2 in the view, `wakeUpPromptCover` in BirdiApp 1, `setHomeSheetOpen` in Home 1, "pre-scheduled 30 seconds later" 0 and "pre-scheduled 60 seconds later" 1 in REQUIREMENTS, "Not yet" 1 in REQUIREMENTS, "ring 30 seconds later" 0 and "ring 60 seconds later" 1 in ROADMAP.
- `bash scripts/swift-test-core.sh` passed 204 tests, `bash scripts/check_guards.sh` printed `guards OK`, and macOS CI run 50408820158 is green.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

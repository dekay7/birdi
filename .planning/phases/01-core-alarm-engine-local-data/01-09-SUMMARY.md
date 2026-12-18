---
phase: 01-core-alarm-engine-local-data
plan: 09
subsystem: scheduling
tags: [alarmkit, swiftdata, userdefaults, observation, swift-concurrency, xctest, macos-ci]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "desiredOccurrences, resyncPlan, reconcile, ScheduledOccurrence, WindowPolicy, applyingEdit, settingEnabled, SoundCatalog (01-01, 01-03, 01-04); BirdiAlarmMetadata and macOS CI (01-06); WakeAlarm, BirdiModelContainer, mapping helpers (01-07); AlarmDisplay.title (01-10)"
provides:
  - "AlarmEngine seam (EngineAuthorization, AlarmEngineError, EngineAlarmRequest) with FakeAlarmEngine and the AlarmKit-backed AlarmKitEngine using only .fixed(Date) schedules"
  - "ScheduledOccurrenceStore: per-device UserDefaults mapping under birdi.scheduledOccurrences.v1, saved sorted, corrupt data reads as empty"
  - "DeviceSettings.ringAlarmsOnThisDevice (key birdi.ringAlarmsOnThisDevice, default off on iPad and on for iPhone)"
  - "AlarmScheduler: single-flight resyncAll, shared just-in-time authorization, ring toggle, limit handling, orphan cleanup, hooks for plans 01-11, 01-14 and 01-15, startObserving"
  - "AlarmLibrary: create, update, setEnabled and delete that save to SwiftData and then resync"
affects: [01-11, 01-12, 01-13, 01-14, 01-15]

estimate:
  tokens: 70000
  raw_tokens: 70000
  tasks: 3
  confidence: low
actuals:
  tokens: 17014
  tasks: 3
  commits: 6
plan_head_before: f7702dab6f2ce7e77365a3f17d09279ddcb7d360
plan_head_after: 421f9206f369ff2dec33edb42324b0ee1fe595e9

tech-stack:
  added: []
  patterns:
    - "All scheduling I/O sits behind an AlarmEngine protocol so the whole resync flow runs against a fake in CI"
    - "Single-flight with a follow-up flag: a call during a running pass sets needsAnotherPass and awaits the shared Task; the loop clears the flag as each pass begins"
    - "The store is the source of truth for what Birdi owns; a live AlarmKit alarm it does not list is an orphan and is cancelled before new alarms are scheduled"
    - "Store is saved after every successful cancel or schedule, not once at the end"
    - "Shared in-flight Task for permission requests so racing callers get one prompt"

key-files:
  created:
    - Birdi/Services/AlarmEngine.swift
    - Birdi/Services/AlarmKitEngine.swift
    - Birdi/Services/ScheduledOccurrenceStore.swift
    - Birdi/Services/DeviceSettings.swift
    - Birdi/Services/AlarmScheduler.swift
    - Birdi/Services/AlarmLibrary.swift
    - BirdiTests/AlarmSchedulerTests.swift
    - BirdiTests/ScheduledOccurrenceStoreTests.swift
    - BirdiTests/AlarmLibraryTests.swift
  modified:
    - project.yml

key-decisions:
  - "resyncAll is single-flight with a coalesced follow-up pass; passCount is exposed so tests can prove three overlapping calls produce exactly two passes"
  - "Orphan cleanup runs before new alarms are scheduled (the plan said after), so orphans do not hold slots under AlarmKit's limit"
  - "The ring-toggle-off check runs before the authorization check, so turning the toggle off still cancels leftovers even when permission is denied"
  - "On ring-off an alerting alarm is left alone and stays in the store until it stops; everything else is cancelled and the store is rewritten"
  - "On maximumLimitReached the scheduler stops at the first refusal and keeps what is already scheduled; notAuthorized stops the pass and marks authorization denied; any other engine error is recorded and the next occurrence is still tried"
  - "BirdiWidgets now depends on the BirdiCore package directly, because adding BirdiShared to the test target made Xcode build BirdiShared as a dynamic package framework that does not carry BirdiCore symbols into the widget"
  - "On iOS 26.0 the alert uses the stopButton initializer because the title-only initializer needs iOS 26.1"

patterns-established:
  - "Test harness: SchedulerHarness builds a scheduler on a FakeAlarmEngine, in-memory container, throwaway UserDefaults suite and a movable TestClock, fixed at Monday 2026-12-21 12:00 New York so the default alarm has exactly 10 occurrences"
  - "Call AlarmManager.shared directly from the engine; routing it through a main-actor property trips Swift 6 sending checks"

requirements-completed: [SCHED-02, SCHED-03, SCHED-06, SCHED-07, SET-01, HOME-01]

coverage:
  - id: D1
    description: "One saved alarm becomes one fixed-date AlarmKit alarm per occurrence in the 14-day window, nearest first, at the right wall-clock time, and a second pass with unchanged data schedules and cancels nothing"
    requirement: SCHED-02
    verification:
      - kind: unit
        ref: "BirdiTests/AlarmSchedulerTests.swift#testTracerOneSavedAlarmBecomesTenFixedAlarmsRecordedInTheStore (macOS CI run 50335095264, again in 50337719806 and 50339515120)"
        status: pass
    human_judgment: false
  - id: D2
    description: "resyncAll applies the BirdiCore diff: edits cancel only what is no longer desired and schedule only what is missing, and an alerting alarm is never cancelled"
    requirement: SCHED-03
    verification:
      - kind: unit
        ref: "AlarmSchedulerTests.swift#testEditingTheTimeCancelsOldOccurrencesAndSchedulesNewOnes, #testAnAlertingScheduledAlarmIsNeverCancelledByAnEdit (run 50337719806)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Every scheduled AlarmKit ID with alarm ID, fire date and kind is stored per device under birdi.scheduledOccurrences.v1, sorted for stable bytes, saved after each change; a corrupt or empty store rebuilds the window and cancels leftovers"
    requirement: SCHED-06
    verification:
      - kind: unit
        ref: "ScheduledOccurrenceStoreTests.swift (7 tests) and AlarmSchedulerTests.swift#testCorruptStoreIsRebuiltAndLeftoverAlarmsAreCancelled, #testEmptyStoreIsRebuiltTheSameWay, #testUntrackedLiveAlarmsAreCancelledExceptExclusionsAndAlertingOnes (run 50337719806)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Permission is requested just in time from the first alarm save, racing callers share one request, the state is exposed for the denied banner, and while not authorized nothing is scheduled and no alarm data changes"
    requirement: SCHED-07
    verification:
      - kind: unit
        ref: "AlarmSchedulerTests.swift#testConcurrentAuthorizationRequestsAskOnceAndShareTheAnswer, #testNotAuthorizedSchedulesNothingAndLeavesTheAlarmsAlone, #testAuthorizationBecomingAvailableTriggersAResync; AlarmLibraryTests.swift#testCreateInsertsOneAlarmAsksForPermissionOnceAndSchedules, #testCreateWhilePermissionIsDeniedSavesTheAlarmAndSchedulesNothing"
        status: pass
    human_judgment: false
  - id: D5
    description: "Ring Alarms on This Device off cancels this device's Birdi alarms and schedules none without touching any alarm data; the default is off on iPad and on for iPhone; setting the current value changes nothing"
    requirement: SET-01
    verification:
      - kind: unit
        ref: "AlarmSchedulerTests.swift#testRingToggleOffCancelsThisDevicesAlarmsButKeepsTheData, #testRingToggleOffNeverCancelsAnAlertingAlarm, #testSettingRingToItsCurrentValueTriggersNothing, #testRingDefaultsFollowTheDeviceKindAndAStoredValueWins, #testAnIPadStartsQuietAndRingsOnceTurnedOn (run 50337719806)"
        status: pass
    human_judgment: false
  - id: D6
    description: "AlarmLibrary creates, updates, toggles and deletes alarms, saving then resyncing; edits and toggles clear a pending skip; rapid toggles converge on the final value"
    requirement: HOME-01
    verification:
      - kind: unit
        ref: "BirdiTests/AlarmLibraryTests.swift (8 tests, macOS CI run 50339515120)"
        status: pass
    human_judgment: false
  - id: D7
    description: "Limit, tone and optional-feature safety: maximumLimitReached keeps the nearest alarms and records a non-fatal issue; an unknown or empty tone falls back to the system sound; sunrise, challenge and Wake-Up Check settings never stop the primary alarm"
    requirement: SCHED-02
    verification:
      - kind: unit
        ref: "AlarmSchedulerTests.swift#testLimitKeepsTheNearestAlarmsAndRecordsANonFatalIssue, #testLimitStopsAddingMoreAfterTheFirstRefusal, #testUnknownToneFallsBackToTheDefaultSound, #testAToneWithNoFileFallsBackToTheDefaultSound, #testSunriseAndChallengeSettingsNeverChangeWhetherThePrimaryIsScheduled (run 50337719806)"
        status: pass
    human_judgment: false
  - id: D8
    description: "AlarmKitEngine against the real AlarmKit: scheduling a .fixed(Date) alarm, the bundled tone name, authorization prompts and updates, live alarm state, the real alarm limit"
    verification: []
    human_judgment: true
    rationale: "AlarmKitEngine only compiles in CI; no test executes it, because every test uses FakeAlarmEngine. It needs a real device run (the FND-07 spike or plan 01-15's AlarmKit Lab)."

duration: about 1 h 10 min wall clock (includes five macOS CI waits of 8 to 12 min each and one 21 minute stall)
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 09: Scheduler, Occurrence Store, Ring Toggle and Alarm Library Summary

**An AlarmEngine seam over AlarmKit (fixed-date schedules only) with a fake for CI, a per-device occurrence store, a single-flight AlarmScheduler that applies the BirdiCore diff with just-in-time permission, limit handling and orphan cleanup, a Ring Alarms on This Device toggle, and an AlarmLibrary whose every change saves and resyncs, with 42 new XCTest cases green in macOS CI.**

## Performance

- **Duration:** about 1 h 10 min wall clock (about 15:33 to 16:44 UTC), most of it waiting on macOS CI
- **Tasks:** 3 (1 tracer, 2 TDD)
- **Files:** 9 created, 1 modified (`project.yml`)
- **CI:** tracer green on run 50335095264 (after two fix iterations); Task 2 green on 50337719806 (37 app tests); Task 3 green on 50339515120 (45 app tests)

## Accomplishments

- `AlarmEngine` protocol and types as specified, `FakeAlarmEngine` (limit, scheduled-failure, authorization-on-request, per-alarm state, untracked-alarm injection, authorization and live-alarm event emitters) and `AlarmKitEngine`, which builds `AlarmAttributes<BirdiAlarmMetadata>` and `.fixed(request.fireDate)` with `.named(toneFileName)` or the default sound. `check_guards.sh` still prints `guards OK` (no relative schedules).
- `ScheduledOccurrenceStore` stores a JSON array under `birdi.scheduledOccurrences.v1`, sorted by fire date, alarm ID, kind, then AlarmKit ID, with sorted keys, so equal sets give equal bytes. Missing, corrupt or wrong-typed data loads as `[]`.
- `AlarmScheduler.resyncAll` runs reconcile, the optional `eventHandler`, a re-fetch of the alarms, `desiredOccurrences`, `resyncPlan`, cancels, orphan cleanup, then schedules in fire-date order, saving the store after each success. It is single-flight: three overlapping calls produce exactly two passes and all callers return after the final one.
- `requestAuthorizationIfNeeded` shares one in-flight `Task`: three racing callers make `requestCount == 1` and receive the same answer. `authorization` is exposed for the Home banner; a pass while not authorized schedules nothing and writes nothing.
- Ring Alarms on This Device off cancels every non-alerting stored entry and untracked live alarm, empties the store and leaves every `WakeAlarm` field unchanged (asserted by comparing drafts). `setRingAlarmsOnThisDevice(_:)` resyncs only when the value actually changes.
- `maximumLimitReached` keeps the nearest alarms already scheduled, stops at the first refusal and sets `lastIssue = .limitReached(scheduled:)`; unknown or empty tone files fall back to the system sound, and sunrise, challenge and Wake-Up Check settings never block a primary alarm.
- `AlarmLibrary` creates (asking for permission first time), updates and toggles through the BirdiCore `applyingEdit` and `settingEnabled` rules so a pending skip is cleared, deletes, and reports save failures through `lastSaveError`.

## Task Commits

1. **Task 1 (tracer): saved alarm becomes scheduled occurrences recorded in the store**
   - `bbfa40d` feat, tracer code and tests
   - `204cf13` fix, widget link, 26.1 alert initializer and Swift 6 isolation (see Deviations)
2. **Task 2 (TDD): single-flight resync, authorization, ring toggle, caps, orphans, fallbacks**
   - `b73b097` test (RED)
   - `fc2812e` feat (GREEN)
3. **Task 3 (TDD): AlarmLibrary**
   - `87a9ced` test (RED)
   - `421f920` feat (GREEN)

**Plan metadata:** the `docs(01-09)` commit that follows this file.

## Decisions Made

- Single-flight with a coalesced follow-up, exposing `passCount` for tests. A request that arrives before a pass has begun is covered by that pass; a request during a pass gets exactly one follow-up.
- Orphan cleanup before scheduling, not after as the plan listed it. The outcome is the same set of cancelled alarms, but cancelling first frees slots when AlarmKit's limit is the reason new alarms would be refused.
- Ring-off check before the authorization check, so a denied-permission device with leftover alarms still gets cleaned up when the user turns ringing off.
- An alerting alarm is never cancelled by any path (diff, orphan cleanup, ring-off); on ring-off its entry stays in the store until the next pass after it stops.
- `FakeAlarmEngine.requestAuthorization` and `schedule` each suspend once with `Task.yield()` so overlapping callers really interleave in tests.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Widget failed to link BirdiCore after the test target gained BirdiShared**
- **Found during:** Task 1 (first CI run, 50327977492)
- **Issue:** Tests need `import BirdiShared`, so `project.yml` gave `BirdiTests` the BirdiShared package. Xcode then built BirdiShared as a dynamic package framework, and `BirdiWidgets` failed to link with `Undefined symbol: BirdiCore.AlarmDisplay.title(label:)` (and `compactTitle`, `lines`), because the widget used BirdiCore only through BirdiShared's re-export.
- **Fix:** Added `package: BirdiCore` to the `BirdiWidgets` dependencies in `project.yml`, with a comment. The widget calls `AlarmDisplay` directly, so it is a real direct dependency.
- **Files modified:** `project.yml`
- **Verification:** CI run 50335095264 green with the widget linking.
- **Commit:** `204cf13`

**2. [Rule 1 - Bug] Alert initializer without a stop button needs iOS 26.1**
- **Found during:** Task 1 (CI run 50329738270)
- **Issue:** `AlarmPresentation.Alert(title:)` is `@available(iOS 26.1)`, but the deployment target is 26.0.
- **Fix:** `makeAlert(title:)` uses the title-only initializer under `#available(iOS 26.1, *)` and the `stopButton:` initializer (with `AlarmButton`) on 26.0.
- **Files modified:** `Birdi/Services/AlarmKitEngine.swift`
- **Commit:** `204cf13`

**3. [Rule 1 - Bug] Swift 6 data-race error sending `AlarmManager` into async methods**
- **Found during:** Task 1 (CI run 50330532933)
- **Issue:** `sending 'self.manager' risks causing data races` for `requestAuthorization()` and `schedule(id:configuration:)` when reached through a main-actor computed property.
- **Fix:** Call `AlarmManager.shared` directly at each use.
- **Files modified:** `Birdi/Services/AlarmKitEngine.swift`
- **Commit:** `204cf13`

### Other departures from the plan text

- `DeviceSettings.swift` was created in Task 1 rather than Task 2, because the `AlarmScheduler` initializer takes a `DeviceSettings`. Its tests are in Task 2 as planned.
- Additions beyond the interface list: `AlarmScheduler.passCount`, `stopObserving()`, `liveAlarmDebounce` (default 1 s, so the debounce test does not wait a second) and `setRingAlarmsOnThisDevice(_:)`; `FakeAlarmEngine` test controls (`authorizationOnRequest`, `scheduleFailure`, `insertUntracked`, `emitAuthorization`, `emitLiveAlarms`, `cancelledIDs`, `scheduleCallCount`). None change the specified signatures.
- `project.yml` also gives `BirdiTests` the BirdiShared package (needed to import it in tests).
- **TDD RED not run in CI.** For Tasks 2 and 3 the failing-test commit was made before the implementation, but RED was not executed: the tests reference members that did not exist yet (and for Task 3 the whole `AlarmLibrary` type), so they fail to compile by construction, and a macOS run costs about 10 minutes. The GREEN runs are the only CI evidence.
- A network drop during CI run 50330532933 made `ci-verify.sh` report failure for the wrong reason and skip deleting its temporary remote branch `ci/verify-0fb37805f310`. The real run had failed on the compile error above. I deleted that temporary branch by hand; `git ls-remote origin 'refs/heads/ci/*'` is empty now.

**Total deviations:** 3 auto-fixed (1 blocking, 2 bugs), plus the departures above.
**Impact:** none on the plan's behavior; the three fixes were build-configuration or API-availability corrections found by CI.

## Authentication Gates

None.

## Issues Encountered

None open. The tracer needed three CI iterations (the three fixes above); Tasks 2 and 3 were green on the first run.

## Known Stubs

None. `includeWakeUpChecks`, `handledProvider`, `orphanExclusions` and `eventHandler` have working defaults and are the documented hooks for plans 01-11, 01-14 and 01-15.

## Threat Flags

None. T-01-18 (limit), T-01-19 (corrupt store self-heals and orphans are cancelled) and T-01-20 (missing tone falls back to the default sound) are mitigated and tested. T-01-SC: no package installs. No new network, auth or file-access surface.

## Not Verified

- **`AlarmKitEngine` has never run.** CI only compiles it; every test uses `FakeAlarmEngine`, and the simulator tests never call AlarmKit. Unconfirmed on a device: that `.named("crisp_chime.caf")` plays the bundled tone, that `authorizationUpdates` and `alarmUpdates` deliver what the observers expect, that `AlarmManager.shared.alarms` is read correctly (it is wrapped in `try?`, so a failure there would look like "no live alarms" and make every stored entry look vanished), and what the real alarm ceiling is. The FND-07 device spike or plan 01-15's AlarmKit Lab is the first place these can be checked.
- **iOS 26.0 path of `makeAlert`** (stop-button initializer) was compiled but never run; CI simulators run a newer OS.
- **Authorization prompt behavior** (what AlarmKit does when `requestAuthorization()` is called while already determined, and what it does after the user revokes permission in Settings) is assumed, not observed.
- **Concurrency tests rely on main-actor scheduling order** (`Task.yield()` between creating tasks). They passed three times in CI, but they are timing-shaped, not formally proven.
- Nothing was built or run locally (Linux, no Swift toolchain for the app). `scripts/check_guards.sh` was the only local check.

## User Setup Required

None.

## Next Phase Readiness

- Plan 01-11 can set `scheduler.eventHandler` and `scheduler.handledProvider`; the handler runs after reconcile and the alarms are re-read before the diff.
- Plan 01-13 can bind Home to `scheduler.authorization` and `scheduler.lastIssue`, call `AlarmLibrary`, and call `scheduler.setRingAlarmsOnThisDevice(_:)` for the Settings toggle.
- Plan 01-14 sets `scheduler.includeWakeUpChecks`; plan 01-15 sets `scheduler.orphanExclusions`.
- Something still has to construct the real `AlarmScheduler` (with `AlarmKitEngine`, `UserDefaults.standard`, `UIDevice.current.userInterfaceIdiom == .pad`, the bundled `SoundCatalog`) and call `startObserving()` at launch; `BirdiApp` does not yet.

## Self-Check: PASSED

- All nine created files exist; commits `bbfa40d`, `204cf13`, `b73b097`, `fc2812e`, `87a9ced` and `421f920` are ancestors of HEAD; `git rev-list --count f7702da..HEAD` gave 6 before this file.
- Acceptance greps: `.fixed(` 2, `birdi.scheduledOccurrences.v1` 2, `resyncPlan(` 1, `birdi.ringAlarmsOnThisDevice` 2, `orphanExclusions` 3 (needs 2), `limitReached` in tests 1 or more, `requestCount` in tests 3, `requestAuthorizationIfNeeded` in AlarmLibrary 1, `resyncAll(reason:` in AlarmLibrary 4, `skippedOccurrence` in AlarmLibraryTests 5. `bash scripts/check_guards.sh` prints `guards OK`.
- Plan verification: `bash scripts/ci-verify.sh ci-macos.yml` ended `ci-verify: ci-macos.yml success run 50339515120` on the final code, with 45 app tests run and no failed test case.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

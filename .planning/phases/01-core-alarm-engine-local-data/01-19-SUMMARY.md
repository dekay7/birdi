---
phase: 01-core-alarm-engine-local-data
plan: 19
subsystem: scheduler-safety-and-deploy-gate
tags: [alarmkit, swiftdata, resync, failure-handling, github-actions, gitignore, guards, birdicore, swift-testing, xctest]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "AlarmScheduler single-flight resync and the orphan sweep (01-05), AppServices composition root and storageProblem (01-06, 01-08), the recorder and handler hook (01-11), the home banner (01-12), the notification delegate guard 8 and the prompt rule (01-17, 01-18), scripts/ci-verify.sh and the deploy workflow (01-05, 01-08)"
provides:
  - "BirdiCore ResyncPause, ScheduleStatus and scheduleStatus(...): the one Home banner priority and every banner message, Linux-tested"
  - "AlarmScheduler store gate and two read gates: a failed store open, a failed saved-alarm read and a failed AlarmKit read each end the pass with nothing cancelled, scheduled, swept or saved, and are reported through AlarmScheduler.pause"
  - "AlarmEngine.readLiveAlarms() throws; AlarmKitEngine no longer turns a failed read into an empty list; FakeAlarmEngine.liveReadFailure"
  - "AppServices.make(makeContainer:) seam and the store-opened flag handed to the scheduler"
  - "ScheduleStatusBanner.status(services:), the paused banner at top priority"
  - "deploy.yml guards and core prerequisite jobs, testflight needs both, every job main-only"
  - ".gitignore lines for /feedback/ and /tmp-images/ and guards 9 to 11 in scripts/check_guards.sh"

affects: [phase-01-close, deploy, 01-REVIEW-deferred-findings]

estimate:
  tokens: 55000
  raw_tokens: 55000
  tasks: 3
  confidence: low
actuals:
  tokens: 13854
  tasks: 3
  commits: 6
plan_head_before: b932fb55d050f375b393df83d894731c9e89f7ef
plan_head_after: 136d2d30f927d25f7d172744f620a397b1cd0260

tech-stack:
  added: []
  patterns:
    - "A resync pass gates on every input it cannot trust and ends untouched, recording why in an observable pause; a failed read is never an empty list"
    - "Banner priority and copy are one BirdiCore function, so the order and every word are Linux-tested and the view only maps state into it"
    - "Throwing seams for reads (readAlarms closure, readLiveAlarms) with a non-throwing convenience kept out of the scheduler by a guard"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/ScheduleStatus.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ScheduleStatusTests.swift
    - BirdiTests/ResyncSafetyTests.swift
  modified:
    - Birdi/Services/AlarmScheduler.swift
    - Birdi/Services/AlarmEngine.swift
    - Birdi/Services/AlarmKitEngine.swift
    - Birdi/App/AppServices.swift
    - Birdi/Views/Home/ScheduleStatusBanner.swift
    - .github/workflows/deploy.yml
    - .gitignore
    - scripts/check_guards.sh

key-decisions:
  - "The pause is its own state (ResyncPause) with top banner priority and its own words, not a lastIssue; the review's suggested lastIssue = .engine(...) would have shown a message that is wrong here"
  - "The store gate runs before the Ring Alarms on This Device branch: with a store that failed to open, turning ringing off cancels nothing until Birdi is opened again with a working store"
  - "A paused pass leaves lastResync and lastIssue alone; a pass that did not read anything (denied permission, ring-off that ran) clears the read pause"
  - "AlarmEngine keeps a non-throwing liveAlarms() convenience in a protocol extension for the AlarmKit Lab and two recorder tests, documented as display and diagnostics only, and guard 11 keeps the scheduler off it"
  - "makeContainer is an optional closure parameter (nil means the real factory) so no default-argument closure could cost a CI run"
  - "The storage copy says 'Alarm scheduling is paused' and not 'alarms are paused', because the alarms Birdi already scheduled keep ringing"
  - "scripts/ci-verify.sh and both ci workflows are unchanged; WR-07 is solved in .gitignore only, as the user scoped it"

patterns-established:
  - "Spy-engine proof: build a healthy launch first, then a second launch over the same engine and defaults, and show the pass cancels nothing, with a negative control that shows the unguarded pass cancels everything"

requirements-completed: [SCHED-02, SCHED-03, SCHED-06, SCHED-07, FND-03, FND-06]

coverage:
  - id: D1
    description: "A launch whose on-disk store failed to open runs its resync as a pass that cancels nothing, schedules nothing, sweeps nothing and saves nothing, and reports storageUnavailable (CR-01)"
    requirement: "SCHED-06"
    verification:
      - kind: integration
        ref: "BirdiTests/ResyncSafetyTests#testTracerAPassOnAStoreThatFailedToOpenCancelsAndSchedulesNothing"
        status: pass
      - kind: integration
        ref: "BirdiTests/ResyncSafetyTests#testNegativeControlTheSamePassOnAnEmptyHealthyStoreCancelsEverything"
        status: pass
    human_judgment: false
  - id: D2
    description: "A failed saved-alarm read (first read, or second read after the dismissal handler) pauses the pass with fetchFailed, and the next good read recovers without duplicates or losses (CR-01)"
    requirement: "SCHED-03"
    verification:
      - kind: integration
        ref: "BirdiTests/ResyncSafetyTests#testAFailedSavedAlarmReadPausesThePassAndChangesNothing"
        status: pass
      - kind: integration
        ref: "BirdiTests/ResyncSafetyTests#testAFailedSecondReadAfterTheDismissalHandlerAlsoPausesThePass"
        status: pass
    human_judgment: false
  - id: D3
    description: "A failed AlarmKit read pauses the pass (Ring Alarms off branch included) with no false wake record and no double scheduling, while a successfully read empty list is still treated as empty (WR-02)"
    requirement: "SCHED-07"
    verification:
      - kind: integration
        ref: "BirdiTests/ResyncSafetyTests#testAFailedAlarmKitReadPausesThePassBeforeAnyWakeRecordOrReschedule"
        status: pass
      - kind: integration
        ref: "BirdiTests/ResyncSafetyTests#testAnAlarmKitListThatIsReadAndEmptyIsStillTreatedAsEmpty"
        status: pass
    human_judgment: false
  - id: D4
    description: "Home shows the paused message first, from the first frame of a failed-open launch; the order and every message are one Linux-tested BirdiCore function"
    requirement: "SCHED-07"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ScheduleStatusTests.swift"
        status: pass
      - kind: integration
        ref: "BirdiTests/ResyncSafetyTests#testTheBannerPutsAStorageFailureFirstEvenWhenPermissionIsDenied"
        status: pass
    human_judgment: true
    rationale: "No SwiftUI view was rendered; layout, wrapping at the largest text size and VoiceOver need a person"
  - id: D5
    description: "The deploy workflow runs only from main and only after the guards and BirdiCore tests pass; both private folders are ignored by the tracked .gitignore in a fresh clone; three guards pin the shapes (WR-06, WR-07)"
    requirement: "FND-06"
    verification:
      - kind: other
        ref: "bash scripts/check_guards.sh (guards OK), PyYAML structure check, fresh-clone git check-ignore"
        status: pass
    human_judgment: true
    rationale: "GitHub never ran the new deploy.yml; only the next real deploy proves it"

duration: 100min
completed: 2026-12-19
status: complete
---

# Phase 1 Plan 19: Resync read gates, paused banner and deploy gate Summary

**A resync pass now does nothing when it cannot trust its input: a store that failed to open, a saved-alarm read that throws and an AlarmKit read that throws each end the pass untouched and Home says scheduling is paused; the TestFlight deploy is gated on main and on the guards and BirdiCore tests, and the two private folders are ignored by the tracked .gitignore.**

## Performance

- **Duration:** about 100 min, most of it waiting on macOS CI
- **Started:** 2026-12-19T07:50Z (approx.)
- **Completed:** 2026-12-19T08:30Z (approx.)
- **Tasks:** 3 of 3
- **Files modified:** 11 (3 created, 8 modified)

## Accomplishments

- **CR-01 closed.** `AppServices.make` passes `savedAlarmsAvailable: storageProblem == nil` to the scheduler. `runPass` ends before the Ring Alarms branch when that is false, so the empty in-memory fallback can no longer read as "no alarms" and cancel every real alarm. A spy fake engine over a healthy launch followed by a failed-open launch shows zero cancels, zero new schedule calls, an untouched store and an untouched untracked alarm. The negative control (same two launches, second store opens empty) cancels all eleven alarms, so the zero is the gate and not luck.
- **Fetch failures gated.** The scheduler reads through a throwing `readAlarms` closure. A throw on the first read, or on the second read after the dismissal handler, ends the pass with `fetchFailed`, cancelling and scheduling nothing. The next working pass recovers with the same ten live alarms.
- **WR-02 closed.** `AlarmEngine.readLiveAlarms()` throws; `AlarmKitEngine` has no empty-list fallback left. A failed read ends the pass before reconcile in both the normal and the Ring Alarms off branches: no false wake record, no second scheduling, nothing cancelled. A readable empty AlarmKit still counts as empty.
- **Banner.** BirdiCore `scheduleStatus` is the one priority rule (pause, denied, ring off, limit, scheduling error) and holds all seven messages, with Linux tests for order, exact words, no em dash and no shared messages. The four older messages kept their exact words. `ScheduleStatusBanner.status(services:)` maps scheduler state into it.
- **WR-06 and WR-07.** `deploy.yml` gets `guards` and `core` jobs copied from ci-linux, `testflight` needs both with `success() && github.ref == 'refs/heads/main'`, every job is main-only, the triggers are unchanged. `.gitignore` lists `/feedback/` and `/tmp-images/`. Guards 9 to 11 pin both and the scheduler's read rule.

## Task Commits

Each task was committed atomically (test commit, then fix commit):

1. **Task 1 (tracer): store gate and status rule** - `7f3f5ed` (test), `abb127c` (fix)
2. **Task 2: read gates, throwing AlarmKit read, paused banner** - `bc7ba74` (test), `67023eb` (fix)
3. **Task 3: deploy gate, ignore lines, guards** - `deadb45` (test, guards), `136d2d3` (fix, .gitignore and deploy.yml)

**Plan metadata:** the docs commit that carries this SUMMARY, STATE.md, ROADMAP.md and REQUIREMENTS.md (hash in the final report).

## Files Created/Modified

- `Packages/BirdiCore/Sources/BirdiCore/ScheduleStatus.swift` - ResyncPause, ScheduleStatus, `scheduleStatus(...)` and every banner message
- `Packages/BirdiCore/Tests/BirdiCoreTests/ScheduleStatusTests.swift` - 10 Swift Testing tests (215 BirdiCore tests in total)
- `BirdiTests/ResyncSafetyTests.swift` - 19 spy-engine and banner tests
- `Birdi/Services/AlarmScheduler.swift` - store gate, `readAlarms` seam, `lastPause`/`pause`, read gates, ring-off branch returns whether it ran
- `Birdi/Services/AlarmEngine.swift` - `readLiveAlarms()` throws, non-throwing `liveAlarms()` extension, `FakeAlarmEngine.liveReadFailure`
- `Birdi/Services/AlarmKitEngine.swift` - throwing `readLiveAlarms()`, no empty fallback
- `Birdi/App/AppServices.swift` - `makeContainer` seam and the store-opened flag
- `Birdi/Views/Home/ScheduleStatusBanner.swift` - maps scheduler state into `scheduleStatus`
- `.github/workflows/deploy.yml` - prerequisite jobs, `needs`, main-only conditions, header comment
- `.gitignore` - the two private folders
- `scripts/check_guards.sh` - guards 9 to 11

## Decisions Made

See `key-decisions` above. The ones a person might want to reverse: ring-off does nothing while the store is unavailable, the pause is separate from `lastIssue`, and the non-throwing `liveAlarms()` convenience still exists for display code.

## Deviations from Plan

### Auto-fixed Issues

None needed: every task compiled and passed CI on its first run.

### Judgment calls inside the plan

- **`makeContainer` is optional (nil means the real factory)**, which the plan offered as the fallback if CI rejected a default-argument closure. I chose it up front to avoid spending a 10-minute run on that question. The acceptance counts (`makeContainer` appears 3 times in AppServices.swift) hold.
- **Tests split by the TDD flow.** Task 1 and Task 2 tests were committed before their fixes and were not run alone on CI (a test commit that references missing symbols does not compile); each fix commit was run on macOS CI and was green. Task 1's BirdiCore test was run red on Linux first (`cannot find type 'ScheduleStatus'`), then green.
- **Extra CI runs.** `ci-verify.sh` pushes a branch, which also triggers the other workflow, so some snapshot pushes ran both workflows. Harmless.

## Guard evidence (Task 3, run before the fixes)

With guards 9 to 11 added and `.gitignore` and `deploy.yml` still at HEAD, `bash scripts/check_guards.sh` printed:

```
GUARD FAILED: gitignore-private-folders: .gitignore:1
GUARD FAILED: gitignore-private-folders: .gitignore:1
GUARD FAILED: deploy-workflow-gated: .github/workflows/deploy.yml:1
GUARD FAILED: deploy-workflow-gated: .github/workflows/deploy.yml:1
```

(one line per missing folder, and one each for the missing `needs:` and the missing main-only conditions). Guard 11 passed because Tasks 1 and 2 were already in; run against the plan-HEAD files (3476d4b) it matched `AlarmScheduler.swift:363`, `AlarmKitEngine.swift:61` and two `liveAlarms(` calls in the scheduler (lines 236, 339). After the fixes: `guards OK`, with guards 1 to 8 (guard 8 included) unchanged.

## Verification run

- `bash scripts/swift-test-core.sh`: 215 tests in 16 suites passed (Linux, podman swift:6.2).
- `bash scripts/check_guards.sh`: `guards OK`.
- `python3 -c ... yaml.safe_load(deploy.yml)` structure check: `deploy.yml structure OK` (three jobs, testflight needs guards and core, every job main-only, triggers exactly push and workflow_dispatch).
- Fresh clone of the committed repo: `git check-ignore -v` ignores `feedback/probe.txt` and `tmp-images/probe.png` through `.gitignore:23` and `.gitignore:24` (the folders' contents were never read or touched).
- `ci-verify.sh ci-macos.yml` snapshot mode: green after Task 1 (run 50463575747), after Task 2 (run 50463825130), and on the final tree (run 50464474443, 242 app tests, 0 failures; BirdiCore 215, BirdiShared 28).
- `ci-verify.sh ci-linux.yml` snapshot mode on the final tree: green (run 50464415513).
- No `deploy.yml` run, no `--main`, no push to main, no asset or icon change. `scripts/ci-verify.sh`, `ci-linux.yml` and `ci-macos.yml` are byte for byte unchanged. `git diff --name-only 3476d4b..HEAD -- BirdiTests` lists only `BirdiTests/ResyncSafetyTests.swift`.

## Not Verified

- **A real storage-open failure was never produced.** A disk store that will not open (full disk, corrupt file, failed migration) cannot be forced on a TestFlight build. The tests inject a container factory that throws for the on-disk request and returns an in-memory container for the fallback, which drives the same catch block in `AppServices.make`. Unproven: that SwiftData's real error lands in that block, and that Birdi still opens and shows Home afterwards on a device.
- **A real fetch that throws mid-session and a real `AlarmManager.alarms` that throws have never been seen.** The fetch is a test closure and the AlarmKit failure is the fake engine's `liveReadFailure`. `AlarmKitEngine.readLiveAlarms` is only compile-checked in CI.
- **"Alarms Birdi already scheduled still ring"** in the paused banner follows from the pass cancelling nothing, which the spy engine shows. It was not shown with a real AlarmKit under a real storage failure.
- **No SwiftUI view was rendered or tapped.** CI compiles the banner and tests `ScheduleStatusBanner.status(services:)` and, through BirdiCore, the priority order and every word. Layout, wrapping of the longer paused message at the largest Dynamic Type sizes and VoiceOver were not seen.
- **Ring Alarms on This Device off, during a store failure,** cancels nothing until Birdi is opened again with a working store (a deliberate decision). Not tried on a device.
- **The deploy workflow is proven here only by structure** (PyYAML parse, the guard, and the two ci-linux commands it copies passing on a runner). GitHub has never run the new `deploy.yml`. What the orchestrator must watch on the next real deploy through `bash scripts/ci-verify.sh deploy.yml --main`:
  1. A run appears for the pushed commit. If GitHub reports a workflow file issue instead, no run is created and ci-verify waits out its 180 seconds and exits 1: fix the YAML.
  2. `guards` and `core` start first and pass on ubuntu; `testflight` starts only after both finished, not in parallel with them.
  3. `testflight` is not skipped on the push to main. If it is skipped, the `if` is wrong.
  4. The run's total time grows by the BirdiCore test time (a few minutes), and `ci-verify.sh deploy.yml --main` still reports `success` for the same commit SHA.
  5. The build number still equals the run number (the existing check step), and the TestFlight upload step is unchanged.
  6. A failing prerequisite must stop the deploy. This was not exercised and cannot be without breaking a check on purpose.
  A snapshot-mode `ci-verify.sh deploy.yml` was deliberately not run: on the pre-change file the same command would deploy from a snapshot branch, and a wrong condition would too. That is the orchestrator's call.
- **The ref condition is not a security boundary** (T-01-46, accepted). The condition lives in the file that runs, so it stops a wrong-branch dispatch but not a person who edits the file on a branch and dispatches it. **The real fix for dispatch restriction is a GitHub Environment limited to main that holds the three signing secrets.** That is a repository settings change for the owner (moving secrets could break the next deploy, so it was not attempted here).
- **WR-07** is proven with a fresh clone of the committed repository (no local exclude file there). It was not proven with a real stray folder in a real snapshot run, because that would need the real folders to be touched.
- **Nothing app-side was built or run locally** (Linux, no Xcode): only BirdiCore ran locally. Everything app-side was compiled and run by macOS CI.

## Follow-up notes (not fixed, no review ID)

- **AlarmEventRecorder** reads wake records with the same optional-try and empty-list shape (`record(for:)` near line 72, the one-time disable fetch near line 124, `recentRecords` near line 167), and **ScheduledOccurrenceStore.load** reads corrupt bytes as an empty store. They cannot start the CR-01 path: they run after the first saved-alarm read of the same pass worked, and the orphan sweep rebuilds a lost store. A wake-record read that fails on its own could still schedule an occurrence the user cancelled with I'm Up, or write a duplicate wake record. The review did not list it and the scope excluded it; left unchanged so the user can decide.
- **Deferred by user decision, untouched:** WR-01, WR-03, WR-04, WR-05, WR-08, IN-01 to IN-07, and the review's extra suggestions (a GitHub Environment, `workflow_call` reuse of CI, extending the FORBIDDEN pattern in `ci-verify.sh`). The Environment is also the note above.
- **Device re-check (user, not blocking):** the Task 2 human-check on a build the user chooses to deploy: open Birdi normally (no paused banner), create, edit, skip, disable and delete an alarm, turn alarm permission off and Ring Alarms off and confirm Home still shows the same two messages in that order, and look at the banner area at the largest text size. Record the result in `01-SPIKE.md` ("Daily-use checks"). Not recorded here because nothing was deployed.

## Known Stubs

None.

## Threat Flags

None. T-01-43, T-01-44, T-01-45, T-01-47 and T-01-48 are mitigated as described above; T-01-46 is accepted with the Environment note.

## Self-Check: PASSED

- Created files exist: `ScheduleStatus.swift`, `ScheduleStatusTests.swift`, `ResyncSafetyTests.swift`.
- Commits exist on `gsd/phase-01`: `7f3f5ed`, `abb127c`, `bc7ba74`, `67023eb`, `deadb45`, `136d2d3`.

---
phase: 01-core-alarm-engine-local-data
plan: 11
subsystem: scheduling
tags: [alarmkit, swiftdata, wake-history, skip-next, im-up, xctest, macos-ci]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "reconcile, ReconcileResult, skipNext, undoSkip, canSkipNext, clearingExpiredSkip, isImUpAvailable, HandledOccurrences, OccurrenceRef (01-03); WakeAlarm, WakeRecord.matching, occurrenceRef (01-07); AlarmScheduler hooks, AlarmLibrary, FakeAlarmEngine (01-09)"
provides:
  - "AlarmEventRecorder: turns reconcile results into one upserted WakeRecord per rung occurrence, marks unanswered Wake-Up Checks, switches fired one-time alarms off, and supplies handledOccurrences and recordedPrimaries to the scheduler"
  - "AlarmScheduler additions: recordedPrimariesProvider, liveObserver, resolved Wake-Up Checks passed to reconcile, now and calendar readable by the library, and a rule that keeps a pending Wake-Up Check after its primary has rung"
  - "AlarmLibrary actions: skipNext, undoSkip, imUp(_:occurrence:) and clearExpiredSkips"
affects: [01-12, 01-13, 01-14, 01-15]

estimate:
  tokens: 50000
  raw_tokens: 50000
  tasks: 2
  confidence: low
actuals:
  tokens: 9524
  tasks: 2
  commits: 3
plan_head_before: 1c942bffe6236e53559c35af94dfbeea59f31f04
plan_head_after: 5e40a4352dc7c3a4dcf509057eb09b68c85acc49

tech-stack:
  added: []
  patterns:
    - "Wake history is written by an upsert on (alarm ID, scheduled time) and guarded a second time by the recorded-primaries set, so the replayed AlarmKit state can never add a duplicate row"
    - "dismissedTime is the pass time when this process watched the alarm alert (noteLive), else the fire time, because AlarmKit does not report when an alarm was stopped"
    - "Library actions call BirdiCore rules through file-level wrappers, because a method named skipNext shadows the global function of the same name"

key-files:
  created:
    - Birdi/Services/AlarmEventRecorder.swift
    - Birdi/Services/AlarmLibrary+Actions.swift
    - BirdiTests/AlarmEventRecorderTests.swift
    - BirdiTests/AlarmActionsFlowTests.swift
  modified:
    - Birdi/Services/AlarmScheduler.swift
    - Birdi/Services/AlarmLibrary.swift

key-decisions:
  - "A Wake-Up Check whose primary has already rung is kept by the resync (alarm still has the check on, check not answered). desiredOccurrences only builds checks for primaries that have not fired, so without this the diff cancelled the check right after the ring and it could never ring or be marked failed"
  - "dismissedTime uses the time the pass ran when the app saw the alarm alerting, and the fire time otherwise; both are documented in the recorder, since AlarmKit never reports the stop time"
  - "AlarmEventRecorder holds the library weakly: the library reaches the scheduler, the scheduler holds the recorder through its hooks, so a strong reference back would be a cycle"
  - "skipNext returns without doing anything when canSkipNext is false, so a second tap while a skip is pending causes no save and no resync"
  - "imUp on a one-time alarm disables it, so that alarm's Wake-Up Check is no longer desired and is cancelled by the resync; for a repeating alarm the check stays"

patterns-established:
  - "Test harness: RecorderHarness wraps SchedulerHarness with an AlarmLibrary and an installed AlarmEventRecorder, and plays a ring as setState(.alerting), noteLive, then engine.cancel"

requirements-completed: [ACT-01, ACT-02, ACT-03, SCHED-05]

coverage:
  - id: D1
    description: "A rung primary alarm becomes exactly one WakeRecord (scheduledTime = occurrence time, dismissedEarly false), even when the same AlarmKit state or the same store entry is replayed on later passes"
    requirement: ACT-03
    verification:
      - kind: unit
        ref: "BirdiTests/AlarmEventRecorderTests.swift#testTracerARungOneTimeAlarmBecomesExactlyOneWakeRecordAndTurnsOff, #testAReplayedStoreEntryDoesNotCreateASecondRecord, #testARungRepeatingOccurrenceIsRecordedOnceAndTheAlarmStaysOn (macOS CI runs 50342541189 and 50344308382)"
        status: pass
    human_judgment: false
  - id: D2
    description: "dismissedTime is the observation time when the app saw the alarm alerting and the fire time when it did not; an alarm still alerting is not recorded yet"
    requirement: ACT-03
    verification:
      - kind: unit
        ref: "AlarmEventRecorderTests.swift#testARungAlarmTheAppNeverSawAlertingGetsItsFireTimeAsDismissedTime, #testAnAlarmThatIsStillAlertingIsNotRecordedYet (run 50342541189)"
        status: pass
    human_judgment: false
  - id: D3
    description: "A one-time alarm is switched off after it rings, and its WakeAlarm row is kept"
    requirement: SCHED-05
    verification:
      - kind: unit
        ref: "AlarmEventRecorderTests.swift#testTracerARungOneTimeAlarmBecomesExactlyOneWakeRecordAndTurnsOff, #testAnAlarmThatIsStillAlertingIsNotRecordedYet (run 50342541189)"
        status: pass
    human_judgment: false
  - id: D4
    description: "An unanswered Wake-Up Check that rang sets wakeUpCheckPassed false on the matching record once, never overwrites an answer already stored, and a resolved check is not scheduled again; the check survives the resync that follows the primary's ring"
    requirement: ACT-03
    verification:
      - kind: unit
        ref: "AlarmEventRecorderTests.swift#testAnUnansweredWakeUpCheckMarksTheRecordFailedAndIsNeverRescheduled, #testHandlingAnUnansweredCheckNeverOverwritesAnAnswerThatIsAlreadyStored (run 50342541189)"
        status: pass
    human_judgment: false
  - id: D5
    description: "Skip Next cancels only the next occurrence of a repeating alarm, disables a one-time alarm, does nothing while a skip is pending, and Undo puts the occurrence back; an expired skip is cleared on the first resync after it passes"
    requirement: ACT-01
    verification:
      - kind: unit
        ref: "BirdiTests/AlarmActionsFlowTests.swift#testSkipNextCancelsOnlyTheNextOccurrenceOfARepeatingAlarm, #testUndoSkipPutsTheSkippedOccurrenceBack, #testSkipNextOnAOneTimeAlarmDisablesItAndCancelsItsOccurrence, #testSkipNextDoesNothingWhileASkipIsAlreadyPending, #testTheSkipIsClearedOnTheFirstResyncAfterItPasses, #testClearExpiredSkipsClearsOnlySkipsThatHavePassed (run 50344308382)"
        status: pass
    human_judgment: false
  - id: D6
    description: "I'm Up cancels exactly that occurrence inside the window (20 minutes with sunrise, 30 without), stores a dismissedEarly record with the tap time, returns false and changes nothing outside the window or after the alarm fired, keeps later occurrences and that occurrence's Wake-Up Check, and disables a one-time alarm"
    requirement: ACT-02
    verification:
      - kind: unit
        ref: "AlarmActionsFlowTests.swift#testImUpInsideTheWindowCancelsThatOccurrenceAndStoresAnEarlyRecord, #testImUpOutsideTheWindowReturnsFalseAndChangesNothing, #testImUpIsNotAvailableAfterTheAlarmHasFired, #testImUpUsesAThirtyMinuteWindowWhenSunriseIsOff, #testImUpKeepsTheWakeUpCheckForThatOccurrenceScheduled, #testImUpOnAOneTimeAlarmDisablesItAfterRecording, #testImUpTwiceKeepsASingleRecord (run 50344308382)"
        status: pass
    human_judgment: false
  - id: D7
    description: "The recorder's handledOccurrences (2 day lookback, no upper bound) and recordedPrimaries (15 day lookback) windows, and the scheduler's liveObserver hearing every live update before the debounce"
    requirement: ACT-03
    verification:
      - kind: unit
        ref: "AlarmEventRecorderTests.swift#testHandledOccurrencesAndRecordedPrimariesUseTheirLookbackWindows, #testTheLiveObserverHearsEveryUpdateBeforeTheResync (run 50342541189)"
        status: pass
    human_judgment: false
  - id: D8
    description: "What real AlarmKit reports after a user stops an alarm (whether it leaves the live alarm list, how soon), which the whole dismissal recording rests on"
    verification: []
    human_judgment: true
    rationale: "Every test uses FakeAlarmEngine, where stopping an alarm is modelled as the alarm leaving the live set. That is the assumption AlarmKitEngine has to meet on a device (FND-07 spike or plan 01-15's AlarmKit Lab)."

duration: about 35 min wall clock, most of it two macOS CI waits of about 10 min each
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 11: Wake History, Skip Next, Undo and I'm Up Summary

**An AlarmEventRecorder that writes one deduplicated WakeRecord per rung alarm, marks unanswered Wake-Up Checks and switches fired one-time alarms off, plus AlarmLibrary Skip Next, Undo and I'm Up that each change exactly one occurrence, with 22 new XCTest cases green in macOS CI.**

## Performance

- **Duration:** about 35 min wall clock
- **Tasks:** 2 (1 tracer, 1 TDD)
- **Files:** 4 created, 2 modified
- **CI:** Task 1 green on run 50342541189 (first attempt, 9 new tests); Task 2 green on run 50344308382 (first attempt, 13 new tests, 67 app tests in total)

## Accomplishments

- `AlarmEventRecorder` as specified. `handle(_:)` upserts a `WakeRecord` per `dismissed` primary through `WakeRecord.matching`, so a replay finds its own row; sets `wakeUpCheckPassed = false` only while it is nil; sets `isEnabled = false` on one-time alarms in `oneTimeAlarmIDsToDisable` without touching other fields; calls `library.clearExpiredSkips()`; saves once if anything changed.
- `handledOccurrences()` returns early dismissals and answered checks from the last 2 days, and `recordedPrimaries()` returns every record from the last 15 days. Neither has an upper time bound, because an I'm Up record belongs to an occurrence that has not fired yet.
- `AlarmScheduler` gained `recordedPrimariesProvider`, `liveObserver` (called on every live update before the debounce), `resolvedWakeUpChecks` from the handled provider, and readable `now` and `calendar`.
- `AlarmLibrary.skipNext`, `undoSkip`, `imUp(_:occurrence:)` and `clearExpiredSkips`. Each saves first and resyncs after. I'm Up is gated by `isImUpAvailable`, writes a `dismissedEarly` record with the tap time, and the resync then cancels exactly that occurrence while later ones and its Wake-Up Check stay.
- 22 tests (9 recorder, 13 actions flow) covering every `<behavior>` line in the plan plus replays, lookback windows, the 30 minute no-sunrise window, double I'm Up, and a pending skip.

## Task Commits

1. **Task 1 (tracer): rung alarm becomes exactly one WakeRecord, fired one-time alarm turns off**
   - `77eb2c9` feat (recorder, scheduler hooks, library visibility, `clearExpiredSkips`, 9 tests)
2. **Task 2 (TDD): Skip Next, Undo, I'm Up and expired-skip clearing**
   - `e470397` test (RED, 13 tests)
   - `5e40a43` feat (GREEN, `AlarmLibrary+Actions.swift`)

**Plan metadata:** the `docs(01-11)` commit that follows this file.

## Decisions Made

- **Pending Wake-Up Checks outlive their primary's ring.** See Deviation 1.
- **`dismissedTime` is the pass time for an alarm the app watched alerting, else the fire time.** The plan says "now() when the app saw that ID alerting"; I read that as the time the pass handled the dismissal, which the debounce keeps within about a second of the live-list change. `noteLive` still records the first time each ID was seen alerting, and only whether it was seen is used.
- **The recorder holds the library weakly** to avoid a reference cycle through the scheduler's hooks. The owner (plan 01-12) must keep the library alive, which it does anyway.
- **`skipNext` is a no-op when `canSkipNext` is false.**
- **A WakeRecord is created for an unanswered check even when no primary row exists**, with `dismissedTime` equal to the original fire time, so the failed check is never lost.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] A pending Wake-Up Check was cancelled by the resync that follows its primary's ring**
- **Found during:** Task 1, while designing the unanswered-check test
- **Issue:** `desiredOccurrences` builds a Wake-Up Check only for a primary that has not fired (`now < fireDate`) or was dismissed early. After the primary rings, the check (live and still in the future) is no longer desired, so `resyncPlan` put it in `toCancel` and the scheduler cancelled it. The check could therefore never ring, and the plan truth "an unanswered Wake-Up Check alarm that rang sets wakeUpCheckPassed false" was unreachable. This applies to repeating and one-time alarms alike, and for a one-time alarm the recorder's own disable made it certain.
- **Fix:** In `AlarmScheduler.performPass`, with `includeWakeUpChecks` on, a `.wakeUpCheck` entry is removed from `plan.toCancel` when its original fire time is not after the pass time, its alarm still exists with the check enabled, and the check has no recorded answer. Deleting the alarm, turning the check off, or answering it still cancels it. `handledProvider()` is now read once per pass and reused.
- **Files modified:** `Birdi/Services/AlarmScheduler.swift`
- **Verification:** `testAnUnansweredWakeUpCheckMarksTheRecordFailedAndIsNeverRescheduled` asserts the check is still in the store and the engine after the primary's ring, and by reading the code it would fail without the rule (not run that way). Run 50342541189.
- **Commit:** `77eb2c9`

**2. [Rule 3 - Blocking] The actions extension could not reach private members of `AlarmLibrary`**
- **Found during:** Task 1 (planning the extension)
- **Issue:** `AlarmLibrary+Actions.swift` is a separate file, but `modelContext`, `scheduler` and `save()` were `private`, and `AlarmLibrary.swift` is not in this plan's `files_modified`.
- **Fix:** Dropped `private` on those three members (comment added). No other change to the file. Also made `AlarmScheduler.now` and `calendar` internal; the plan's interface list already treats them as consumable.
- **Files modified:** `Birdi/Services/AlarmLibrary.swift`, `Birdi/Services/AlarmScheduler.swift`
- **Commit:** `77eb2c9`

### Other departures from the plan text

- `clearExpiredSkips` was created in Task 1 (in `AlarmLibrary+Actions.swift`) instead of Task 2, because `AlarmEventRecorder.handle` calls it and Task 1 had to compile on its own. The rest of the file arrived in Task 2.
- **TDD RED not run in CI**, as in plan 01-09. The RED commit `e470397` was made before the implementation, but its tests reference members that did not exist, so they fail to compile by construction, and a macOS run costs about 10 minutes. The only CI evidence is the GREEN run.
- `ci-verify.sh` snapshots with `git add -A`, which would push the user's untracked `tmp-images/` folder to a temporary public branch. I added `/tmp-images/` to `.git/info/exclude` (local only, like `.planning/state.json`), which leaves the script and the folder untouched; `git status` no longer lists the folder. Remove that line to undo it.
- Extra tests beyond the plan's list: lookback windows, live observer, replayed store entry, never overwriting an answered check, pending skip, 30 minute window, double I'm Up.

**Total deviations:** 2 auto-fixed (1 bug, 1 blocking), plus the departures above.
**Impact:** Deviation 1 changes scheduler behaviour that plan 01-09 shipped; without it plan 01-14's Wake-Up Check could not work at all.

## Authentication Gates

None.

## Issues Encountered

None. Both CI runs were green on the first attempt.

## Known Stubs

None.

## Threat Flags

None. T-01-22 is mitigated and tested (upsert by alarm ID and scheduled time, a second guard from `recordedPrimaries`, fire-time fallback documented in the recorder). T-01-SC: no package installs. No new network, auth or file-access surface.

## Not Verified

- **Nothing here has touched real AlarmKit.** Recording rests on the assumption that a stopped alarm leaves AlarmKit's live list, and that the alarm list updates promptly. If AlarmKit instead keeps a stopped fixed-date alarm in some `other` state, `reconcile` would treat it as still live and no `WakeRecord` would be written. This needs the device spike or plan 01-15's AlarmKit Lab.
- **`install(on:library:)` is called by nothing yet.** Plan 01-12 has to create the recorder and call it at startup. Until then the hooks are inert in the running app.
- **`dismissedTime` is an approximation.** It is the time the app noticed the alarm was gone, not the moment the user pressed Stop. An alarm dismissed while the app was not running gets its fire time.
- **Concurrency of the live observer test** (`testTheLiveObserverHearsEveryUpdateBeforeTheResync`) waits up to about 0.5 s for the stream; it passed once in CI and is timing-shaped.
- Nothing was built or run locally (Linux, no Swift toolchain for the app). `scripts/check_guards.sh` printed `guards OK`.

## Edge cases worth knowing (not covered by the plan)

- Skip Next on an occurrence the user already ended with I'm Up marks that already-gone occurrence as skipped, so the Skip Next action would appear to do nothing. The Home screen (plan 01-13) should not offer it in that state, or skip the next occurrence after it.
- `undoSkip` only clears `skippedOccurrence`. A one-time alarm that Skip Next switched off has no skip to clear, so undoing it needs `setEnabled(true)`.
- A one-time alarm re-enabled while its old, still-alerting entry is in the store is switched off again on the next pass, until that entry leaves the store.
- After I'm Up on a one-time alarm the alarm is disabled, so its Wake-Up Check is cancelled by the next resync (a repeating alarm keeps it).

## User Setup Required

None.

## Next Phase Readiness

- Plan 01-12 should construct `AlarmEventRecorder(modelContext:now:)` and call `install(on: scheduler, library: library)` at startup, keeping the library alive.
- Plan 01-13 can call `library.skipNext`, `undoSkip` and `imUp(_:occurrence:)`; `imUp` returns false when the window is closed, which is the signal to hide or ignore the button.
- Plan 01-14 relies on the retained pending check and on `handledOccurrences().resolvedWakeUpChecks` (records with a non-nil `wakeUpCheckPassed`).
- Plan 01-15 is untouched by this plan.

## Self-Check: PASSED

- All four created files exist; commits `77eb2c9`, `e470397` and `5e40a43` are ancestors of HEAD; `git rev-list --count 1c942bf..HEAD` gave 3 before this file.
- Acceptance greps: `WakeRecord.matching` in the recorder 1, `oneTimeAlarmIDsToDisable` in the recorder 3, `recordedPrimariesProvider` in the scheduler 2, `isImUpAvailable(` in the actions file 1, `dismissedEarly` in AlarmActionsFlowTests 2, `undoSkip` in AlarmActionsFlowTests 1. `bash scripts/check_guards.sh` prints `guards OK`.
- Plan verification: `bash scripts/ci-verify.sh ci-macos.yml` ended `ci-verify: ci-macos.yml success run 50344308382` on the final code, with 67 app tests run and no failed test case (AlarmEventRecorderTests 9, AlarmActionsFlowTests 13). The temporary `ci/*` remote branches were removed by the script (`git ls-remote origin 'refs/heads/ci/*'` is empty).

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

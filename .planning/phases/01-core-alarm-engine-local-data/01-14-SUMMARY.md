---
phase: 01-core-alarm-engine-local-data
plan: 14
subsystem: wake-up-check
tags: [usernotifications, alarmkit, swiftui, swiftdata, xctest, macos-ci]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "WakeUpCheckTiming, wakeUpCheckTimes, ScheduledOccurrence, OccurrenceKind.wakeUpCheck, desiredOccurrences with includeWakeUpChecks (01-01, 01-03); AlarmScheduler, FakeAlarmEngine (01-09); AlarmEventRecorder, handledOccurrences, the pending-check retention rule (01-11); AppServices, AlarmEditorView, AlarmsHomeView (01-12); editor sections pattern (01-13)"
provides:
  - "WakeUpCheckNotifier protocol with UserNotificationsCheckNotifier (WAKE_UP_CHECK category, IM_UP action, 'Are you up?' content) and FakeWakeUpCheckNotifier"
  - "WakeUpCheckCoordinator: follows every resync and keeps one pending notification per Wake-Up Check alarm, flips scheduler.includeWakeUpChecks with the notification permission, confirms a check, and produces denied-notification notices"
  - "AlarmScheduler.afterResync hook, called at the end of every pass"
  - "AppDelegate: owns the services graph, registers the notification delegate and category before the first scene, routes 'I'm up' and a tap on the notification to confirm"
  - "WakeUpCheckSection in the editor and WakeUpCheckNoticesView on Home"

affects: [01-16]

estimate:
  tokens: 65000
  raw_tokens: 65000
  tasks: 3
  confidence: low
actuals:
  tokens: 16261
  tasks: 3
  commits: 4
plan_head_before: 8c09d286795bcd812817f46e4e46f2dda5448da6
plan_head_after: b72bc350a830f7504cd0cf1b0b0435de4425dc9c

tech-stack:
  added: []
  patterns:
    - "The notification side sits behind a small protocol (WakeUpCheckNotifier) with a fake, like AlarmEngine, so the whole check flow runs in CI"
    - "afterResync runs inside the scheduler's pass, so a hook must never call resyncAll and wait for it; recovery from a failed add is a direct engine cancel and the next pass retries"
    - "The notification delegate reads its response into a Sendable WakeUpCheckPayload off the main actor, then hops to the main actor"
    - "A notification payload names an alarm and an original time only; the AlarmKit ID is always looked up in the local store"

key-files:
  created:
    - Birdi/Services/WakeUpCheckNotifier.swift
    - Birdi/Services/WakeUpCheckCoordinator.swift
    - Birdi/App/AppDelegate.swift
    - Birdi/Views/Editor/WakeUpCheckSection.swift
    - Birdi/Views/Home/WakeUpCheckNoticesView.swift
    - BirdiTests/WakeUpCheckTests.swift
  modified:
    - Birdi/Services/AlarmScheduler.swift
    - Birdi/App/AppServices.swift
    - Birdi/App/BirdiApp.swift
    - Birdi/App/AppLifecycle.swift
    - Birdi/Views/Editor/AlarmEditorView.swift
    - Birdi/Views/Home/AlarmsHomeView.swift

key-decisions:
  - "A failed notification add cancels the paired check alarm directly through the engine and does not resync at once: afterResync runs inside the single-flight pass, so awaiting resyncAll there would wait on itself, and an immediate resync would re-create the alarm and fail again in a loop. The store keeps a stale entry, the next pass sees it as vanished, schedules the pair again and retries the notification"
  - "Every resync the app lifecycle starts, and confirm itself, reads the notification permission first. A background refresh or a tap on 'I'm up' can start a fresh process where includeWakeUpChecks is still false, and a pass then would cancel every check alarm"
  - "confirm writes the WakeRecord (passed = true) before its first suspension, then cancels the alarm, so two confirmations started together cancel once"
  - "A notification is added only while its time is still ahead, so a notification already shown is never shown a second time in the 30 seconds before its alarm"
  - "AppDelegate owns the services graph and the lifecycle, and BirdiApp reads them from it, so the delegate registered at launch and the views share one scheduler"
  - "The delegate uses the async, nonisolated delegate methods and a Sendable payload struct, so it does not depend on which executor the system calls it on"

patterns-established:
  - "Test rig: AppServices.make with FakeAlarmEngine, FakeWakeUpCheckNotifier, a movable TestClock and a throwaway defaults suite"

requirements-completed: [CHK-01, CHK-02]

coverage:
  - id: D1
    description: "A Wake-Up Check alarm and its notification are scheduled together: the notification at the original time plus the delay (3, 5, 10 or 15 minutes) and the AlarmKit alarm 30 seconds later, with notification id wakeupcheck.<alarm id>.<epoch>"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "BirdiTests/WakeUpCheckTests.swift#testTracerACheckAlarmAndItsNotificationAreScheduledTogether, #testTheDelayPickerValueSetsTheNotificationTime, #testRepeatingAlarmGetsOneNotificationPerOccurrenceWithinTheCaps (macOS CI run 50365443172)"
        status: pass
    human_judgment: false
  - id: D2
    description: "Notifications stay in step with the check alarms: a second resync or sync adds and removes nothing, turning the check off or deleting the alarm removes the notification, a shown notification is not re-added, a stray one is removed, and a failed add cancels the paired alarm and the next resync restores the pair"
    requirement: CHK-01
    verification:
      - kind: unit
        ref: "WakeUpCheckTests.swift#testASecondResyncAddsAndRemovesNoNotifications, #testSyncingTheSameEntriesTwiceAddsAndRemovesNothing, #testTurningTheCheckOffRemovesTheNotificationAndTheCheckAlarm, #testDeletingTheAlarmRemovesItsNotification, #testAShownNotificationIsNotAddedAgainBeforeItsAlarmRings, #testAStrayPendingCheckNotificationIsRemoved, #testWhenTheNotificationCannotBeAddedTheCheckAlarmIsCancelledAndThePrimaryStays, #testThePairIsRestoredByTheNextResyncOnceTheNotifierWorks (run 50365443172)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Checks are planned only while notifications are authorized: denied schedules no check alarm or notification and keeps the primary, revoking cancels them on the next refresh and resync, not-determined schedules none until the permission is granted, and the permission is asked once"
    requirement: CHK-01
    verification:
      - kind: unit
        ref: "WakeUpCheckTests.swift#testDeniedNotificationsScheduleNoCheckAndKeepThePrimary, #testRevokingNotificationsCancelsTheCheckOnTheNextRefreshAndResync, #testNotDeterminedSchedulesNoCheckUntilThePermissionIsGranted, #testAskingAgainAfterTheAnswerDoesNotPromptTwice (run 50365443172)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Confirming a check cancels its AlarmKit alarm (found in the local store), records wakeUpCheckPassed = true once on one record, is not rescheduled by a later resync, cancels once for a repeated or simultaneous confirmation, changes nothing after a recorded failure, ignores malformed, forged, stale and AlarmKit-ID-carrying payloads, converges when it arrives during a resync, and reads the permission before its resync"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "WakeUpCheckTests.swift#testConfirmCancelsTheCheckAlarmAndRecordsThePassOnce, #testAFollowingResyncDoesNotScheduleTheCheckAgain, #testConfirmingTheSameCheckTwiceCancelsOnceAndKeepsOneRecord, #testTwoConfirmationsStartedTogetherCancelOnce, #testConfirmAfterTheCheckWasMarkedFailedChangesNothing, #testConfirmOnAnEarlyDismissedRecordSetsPassedOnThatRecord, #testMalformedUserInfoIsIgnored, #testAPayloadForAnAlarmBirdiDoesNotHaveIsIgnored, #testAStaleNotificationForAnOccurrenceBirdiNeverScheduledIsIgnored, #testAnAlarmKitIDInThePayloadIsNeverUsed, #testAConfirmationDuringAResyncIsAppliedAndTheCheckStaysGone, #testConfirmReadsThePermissionBeforeItsResyncSoOtherChecksSurvive (run 50365443172)"
        status: pass
    human_judgment: false
  - id: D5
    description: "The denied-notifications fallback: one notice per check that could not run in the last 24 hours, worded as the plan says, none while notifications are allowed or when the check was answered, failed, or off, dismissals stored under birdi.dismissedCheckNotices.v1 (newest 50) and kept across a relaunch"
    requirement: CHK-01
    verification:
      - kind: unit
        ref: "WakeUpCheckTests.swift#testADeniedCheckProducesOneNoticeWithTheAlarmTime, #testNoNoticeWhileNotificationsAreAllowed, #testNoNoticeWhenTheCheckWasAnsweredOrFailedOrNeverOn, #testNoNoticeForARecordOlderThanADayOrInTheFuture, #testDismissingANoticeHidesItAndSurvivesARelaunch, #testOnlyTheNewestFiftyDismissalsAreKept (run 50365443172)"
        status: pass
    human_judgment: false
  - id: D6
    description: "Tapping 'I'm up' on the real notification, or the notification itself, while the app is closed, in the background or open, reaches the delegate registered at launch, silences the follow-up alarm and does not open the app for the action; the notification arrives at the right time and in a Focus"
    requirement: CHK-02
    verification: []
    human_judgment: true
    rationale: "Only the logic behind the delegate is tested, through the fake notifier and the coordinator. Nothing here ran UserNotifications, the delegate, the category button, a cold launch from an action tap, or a real AlarmKit alarm. Plan 01-16 is the device session (RESEARCH A9: that the action does not need .foreground)."
  - id: D7
    description: "The editor's Wake-Up Check section (toggle, delay picker, footer, denied note) and the Home notices look right, the permission prompt appears when the toggle goes on and the toggle returns to off when the answer is no"
    requirement: CHK-01
    verification: []
    human_judgment: true
    rationale: "CI compiled the views and ran the coordinator logic they call (permission request, denied state, notices), but no test renders or taps a SwiftUI view. The plan's human-check asks for a look on the device."

duration: about 20 min wall clock (two macOS CI runs of about 8 and 15 min ran in parallel with the work)
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 14: Wake-Up Check Summary

**A Wake-Up Check that schedules an "Are you up?" notification (with an "I'm up" action) at the original time plus the delay and an AlarmKit alarm 30 seconds later as one pair, cancels the alarm and records the pass once when the user confirms through a delegate registered before the first scene, and falls back to a short note and in-app notices when notifications are off, with 37 new app tests green in macOS CI.**

## Performance

- **Duration:** about 20 min wall clock (18:46 to 19:06 UTC), mostly two macOS CI waits
- **Tasks:** 3 (1 tracer, 1 TDD, 1 auto)
- **Files:** 6 created, 6 modified (one more than the plan lists: `AppLifecycle.swift`)
- **CI:** the tracer's first run (50364475860) failed to compile the test file only (the test rig structs were not main-actor isolated); the app target, including all of Tasks 1 to 3's code at that point, built. After the one-line fix, run 50365443172 was green on the final code: 159 app tests (37 new in `WakeUpCheckTests`), BirdiCore and BirdiShared unchanged.
- **Local:** `bash scripts/check_guards.sh` printed `guards OK`. Nothing app-side was built or run locally (Linux, no Xcode).

## Accomplishments

- **`WakeUpCheckNotifier.swift`**: `NotificationAuthorization`, `CheckNotification` (id `wakeupcheck.<alarm id>.<epoch seconds>`), `WakeUpCheckPayload` (the only thing read back from a notification), the protocol, the `UNUserNotificationCenter` implementation (title "Are you up?", body "Tap I'm up so your Wake-Up Check alarm stays quiet.", category `WAKE_UP_CHECK`, action `IM_UP` titled "I'm up" with no `.foreground`, a time-interval trigger of `max(1, notifyAt - now)`) and a fake with controls (`state`, `answerOnRequest`, `addFailure`, `markDelivered`).
- **`AlarmScheduler.afterResync`**: called with the saved store entries at the end of every pass, including the ring-off and denied exits, so notifications are removed when their alarms are.
- **`WakeUpCheckCoordinator`**: `refreshAuthorization()` sets `scheduler.includeWakeUpChecks` to "notifications authorized" (D-08); `requestAuthorization()` (an addition) asks the system once; `sync(entries:)` makes the pending notifications match the check alarms one for one; `confirm` (below); `pendingNotices` and `dismissNotice`.
- **Confirm (CHK-02):** `confirm(userInfo:)` and `confirm(_ payload:)` ignore a payload for an alarm that does not exist, an occurrence that is neither scheduled nor recorded, and a check that already has an answer. Otherwise they write `wakeUpCheckPassed = true` (creating the record if the recorder has not written it yet), cancel the AlarmKit alarm found in the store, remove the notification, read the permission, and resync with `.alarmEvent`. The resolved check is not scheduled again.
- **`AppDelegate`**: owns `services` and `lifecycle`, sets the `UNUserNotificationCenter` delegate and `setNotificationCategories` in `application(_:didFinishLaunchingWithOptions:)`, answers `willPresent` with banner and sound, and treats both `IM_UP` and `UNNotificationDefaultActionIdentifier` as a confirmation. `BirdiApp` now uses `@UIApplicationDelegateAdaptor` and reads the services from the delegate. A hosted test run still gets `AppServices.forTestHost()` and does not register the center delegate.
- **Editor and Home:** `WakeUpCheckSection` (toggle off by default, "Check after" picker over `WakeUpCheckTiming.delayOptions` as "3 min" to "15 min", the footer from the plan, permission asked when the toggle goes on and the toggle set back off on a "no", a note instead of the toggle while denied) after Audio in `AlarmEditorView`; `WakeUpCheckNoticesView` above the alarm list, under the schedule banner, each notice with a Dismiss button.
- **`AppServices`** builds the coordinator after the services it follows (`wakeUpNotifier` is a new `make` parameter, defaulting to the fake; `live()` passes the real one) and sets `scheduler.afterResync`. Launch reads the permission before the first pass.

## Task Commits

1. **Task 1 (tracer): a Wake-Up Check alarm and its notification are scheduled together**
   - `38facaf` feat (notifier, coordinator sync, `afterResync`, AppServices and lifecycle wiring, 18 tests)
   - `b72bc35` fix (the test rig structs needed `@MainActor`; the first CI run failed only on that)
2. **Task 2: confirm path through the notification delegate registered at launch**
   - `7b3991f` feat (`confirm`, `AppDelegate`, `BirdiApp` adaptor, 12 tests)
3. **Task 3: editor section, just-in-time permission and denied notices**
   - `9ebfc8d` feat (`WakeUpCheckSection`, `WakeUpCheckNoticesView`, notices in the coordinator, 7 tests)

**Plan metadata:** the `docs(01-14)` commit that follows this file.

## Decisions Made

- **A failed add does not trigger an immediate resync (departure from the plan text, Rule 1 and 3).** The plan says "cancel that entry's AlarmKit check alarm and resync". `afterResync` runs inside the pass, and `resyncAll` called from inside a running pass waits for that same pass, so it would wait on itself. A fire-and-forget resync avoids the deadlock but would re-create the alarm and fail again in a tight loop. So `sync` cancels through the engine and stops. The store keeps a stale entry; the next pass (foreground, edit, any trigger) treats it as vanished, schedules the pair again and retries. Tested by `testThePairIsRestoredByTheNextResyncOnceTheNotifierWorks`.
- **The permission is read before every pass the lifecycle starts, and before confirm's resync.** The plan reads it at launch and on foreground. A background refresh or a cold launch for an "I'm up" tap runs in a process where `includeWakeUpChecks` is still false, and a pass there would cancel every check alarm. `AppLifecycle.resync` and `confirm` now call `refreshAuthorization()` first (tested by `testConfirmReadsThePermissionBeforeItsResyncSoOtherChecksSurvive`).
- **The record is written before the first suspension in `confirm`,** then the alarm is cancelled, so two confirmations started together cancel once.
- **No notification for a time that has passed.** Without it, a check whose notification had been shown 10 seconds ago would be added again on the next resync with a 1 second trigger.
- **`AppDelegate` also owns `lifecycle`.** `BirdiApp` used to build it from its own services; with the delegate owning the services it takes the lifecycle too, so there is one graph.
- **Async, `nonisolated` delegate methods and a `Sendable` payload.** `userInfo` is not `Sendable`, so the delegate reads the response into `WakeUpCheckPayload` before hopping to the main actor. The plan's key link names `confirm(userInfo:)` in the delegate; the delegate calls `confirm(_ payload:)`, and `confirm(userInfo:)` is the same thing behind a parse.
- **`UserNotificationsCheckNotifier.category` is a computed property,** not `static let`, so no non-`Sendable` global is stored.
- **Confirmation needs the alarm to exist and the occurrence to be scheduled or recorded.** The plan says "creating it if missing" for the record; a tap on a stale notification for an occurrence Birdi never scheduled and never recorded creates nothing.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Test rig structs were not main-actor isolated**
- **Found during:** Task 1, first CI run (50364475860)
- **Issue:** `Rig` read main-actor properties from a nonisolated struct; the test target did not compile. The app target had already built.
- **Fix:** `@MainActor` on `Rig` and `Morning`.
- **Files modified:** `BirdiTests/WakeUpCheckTests.swift`
- **Verification:** run 50365443172, 159 tests, 0 failures.
- **Committed in:** `b72bc35`

### Other departures from the plan text

- **[Rule 3 - Blocking] `AppLifecycle.swift` was changed** although it is not in `files_modified`: it refreshes the permission before each lifecycle resync (see Decisions).
- **[Rule 1 - Bug] No immediate resync after a failed notification add** (see Decisions).
- **[Rule 2 - Missing critical functionality]** `confirm` also refreshes the permission, ignores forged and stale payloads (an unknown alarm, or an occurrence neither scheduled nor recorded), and the notices view reads `@Query` results through a `pendingNotices(records:alarms:)` overload so it redraws when history changes.
- **Extra API:** `WakeUpCheckCoordinator.requestAuthorization()`, `WakeUpCheckPayload`, `failedAddCount`, `lastSaveError`, `dismissedNoticeKeys`.
- **Tasks 2 and 3 were verified in one CI run (50365443172)** on the final code, not one per task. The tracer had its own run (the failed one above, then the green one covers it again). No other run failed.
- **Handoff check from plan 01-11, done:** with the retention rule in `AlarmScheduler.performPass` disabled (`if false && includeWakeUpChecks`), a CI run (50365486888, uncommitted snapshot, reverted) failed `AlarmEventRecorderTests.testAnUnansweredWakeUpCheckMarksTheRecordFailedAndIsNeverRescheduled` at lines 209, 210, 221 and 227. So that test does fail without the rule, as 01-11 hoped. The mutation was never committed; `git status` was clean afterwards.
- **More tests than the plan lists:** 37 in `WakeUpCheckTests` (the plan names 4 for Task 1 and 5 for Task 2).

**Total deviations:** 1 auto-fixed bug (test isolation), 1 blocking (AppLifecycle), 1 bug-class departure (failed add), 1 missing-critical addition, plus the departures above.
**Impact:** none on plan 01-16 beyond more to check on the device. `AppServices` grew by `wakeUpChecks` and the `wakeUpNotifier` parameter; `BirdiApp` no longer creates the services itself.

## Authentication Gates

None.

## Issues Encountered

- The first CI run failed on the test file's isolation (above); fixed and green on the second.
- `scripts/ci-verify.sh` ran in snapshot mode only (nothing pushed to `main`, so no TestFlight deploy), and `git ls-remote origin 'refs/heads/ci/*'` was empty afterwards. `tmp-images/` and `.planning/state.json` were not touched, and no app icon or mascot art changed.

## Known Stubs

None.

## Threat Flags

None. T-01-26 is mitigated and tested: a malformed `userInfo` is ignored, the AlarmKit ID to cancel is found in the local store by alarm, original time and kind and is never read from the payload (`testAnAlarmKitIDInThePayloadIsNeverUsed`, `testMalformedUserInfoIsIgnored`, `testAPayloadForAnAlarmBirdiDoesNotHaveIsIgnored`). T-01-27 is mitigated and tested: checks are planned only while notifications are authorized, and a failed add cancels the paired alarm. T-01-SC: no package installs. New surface: the app now sets itself as the notification delegate and parses notification payloads, both covered by T-01-26.

## Not Verified

- **Nothing here touched `UserNotifications` or real AlarmKit.** CI ran the coordinator against fakes. Not exercised by anything: the permission prompt, a notification actually appearing at the planned time, the "I'm up" button, whether the action leaves the app closed (RESEARCH A9), a cold launch from an action tap, the delegate methods themselves (they compiled, but no test calls them), and `UNTimeIntervalNotificationTrigger` across a reboot or a clock change.
- **That a stopped primary alarm and an answered check behave in real AlarmKit as the fake models them** (the assumption plans 01-11 and 01-15 already carry), and that cancelling a check alarm that is already alerting silences it.
- **Focus modes.** A Sleep Focus may keep the "Are you up?" notification from showing at all; the alarm 30 seconds later would then ring. Not checked, and no Time Sensitive level is requested.
- **No SwiftUI view in this plan has been rendered or tapped.** Unchecked: that the section and the notices read well, that turning the toggle on while undetermined shows the system prompt and that a "no" flips the toggle back (the logic is tested through the coordinator, the view wiring is not), and that the two stacked bars (schedule banner and notices) at the top of Home look right.
- **A notification that was delivered but never answered stays in Notification Center** until the user clears it; Birdi removes it only when the check is confirmed or turned off.
- **iOS caps pending local notifications at 64.** With `maxWakeUpChecks` at 32, Birdi stays under it; nothing tests the cap.
- Nothing app-side was built or run locally (Linux, no Xcode).

## Edge cases worth knowing (not covered by the plan)

- After a failed notification add, the check alarm is absent until the next pass, whatever triggers it; the store still lists it until then.
- Turning ringing off removes the notifications too, because the ring-off path also ends in `afterResync`.
- A one-time alarm's check is cancelled by the resync once the alarm turns itself off after ringing, unless the check is already past its original time and unanswered (the 01-11 retention rule keeps that one).
- A confirmation for a repeating alarm records `dismissedTime` as the original fire time if the recorder had not written the row yet, and the recorder then leaves that row alone.
- A tap on the notification body (not the button) opens the app and also counts as "I'm up".
- With notifications denied the toggle is hidden, so a check turned on earlier stays on in the alarm; it simply is not planned, and Home shows a notice for each ring it missed in the last day.

## User Setup Required

None.

## Next Phase Readiness

- **Plan 01-16's device session** should cover the items under Not Verified, especially: turning the toggle on asks for notification permission once, "I'm up" on a notification (screen locked, app closed, app open) silences the follow-up alarm and does not open the app, ignoring the notification lets the alarm ring and records the check as failed, and a denied permission produces the note in the editor and a notice on Home.
- Phase 1 plans 01-01 to 01-15 are now complete; only 01-16 (device spike, needs the user's iPhone) remains.

## Self-Check: PASSED

- All six created files exist; commits `38facaf`, `7b3991f`, `9ebfc8d` and `b72bc35` are ancestors of HEAD; `git rev-list --count 8c09d28..HEAD` gave 4 before this file.
- Acceptance greps: `WAKE_UP_CHECK` in the notifier 1, `Are you up?` 2, `afterResync` in the scheduler 2, `includeWakeUpChecks` in the coordinator 2, `didFinishLaunchingWithOptions` in AppDelegate 2, `UNNotificationDefaultActionIdentifier` 1, `UIApplicationDelegateAdaptor` in BirdiApp 1, `wakeUpCheckPassed` in the tests 7 or more, `WakeUpCheckTiming.delayOptions` in the section 1, `Wake-Up Check needs notifications` 1, `birdi.dismissedCheckNotices.v1` in the coordinator 1. One key link is met in substance, not by its pattern: the delegate calls `confirm(_ payload:)` rather than `confirm(userInfo:`, for the reason under Decisions.
- Plan verification: `bash scripts/ci-verify.sh ci-macos.yml` ended `ci-verify: ci-macos.yml success run 50365443172` on the final code (159 app tests, 0 failures, 37 in `WakeUpCheckTests`), and `bash scripts/check_guards.sh` prints `guards OK`.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

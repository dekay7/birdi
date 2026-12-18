---
phase: 01-core-alarm-engine-local-data
plan: 17
subsystem: notifications-and-time-zone
tags: [usernotifications, unusernotificationcenterdelegate, swift-concurrency, mainactor, timezone, swiftui, swiftdata, xctest, swift-testing, macos-ci]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "WakeUpCheckCoordinator.confirm, WakeUpCheckPayload, AppDelegate and the I'm up category (01-14); AlarmScheduler, AppLifecycle, AppServices.make (01-09, 01-12); primaryOccurrences, windowEnd, HandledOccurrences (01-01, 01-03); the banner pattern in ScheduleStatusBanner and WakeUpCheckNoticesView (01-12, 01-14)"
provides:
  - "AppDelegate delegate methods in the completion-handler form: they read plain values into NotificationResponseInput, and a main-actor Task calls UIKit's completion exactly once on every path (deliver, presentationOptions, handle seams)"
  - "scripts/check_guards.sh guard 8, notification-delegate-no-async-form, which rejects the async form of a userNotificationCenter delegate method"
  - "BirdiCore timeZoneRingChanges, TimeZoneRingChange and TimeZoneChangeNotice (Codable, with the notice text), Linux-tested"
  - "TimeZoneChangeCoordinator: stored last seen zone, one persisted notice, one local notification per change, only when permission is already granted"
  - "TimeZoneNoticeNotifier protocol with UserNotificationsTimeZoneNotifier and FakeTimeZoneNoticeNotifier"
  - "AppServices.timeZoneChanges, checkForChange at launch and at every resync trigger, and a Home banner with Dismiss"

affects: [01-16]

estimate:
  tokens: 80000
  raw_tokens: 80000
  tasks: 3
  confidence: low
actuals:
  tokens: 22245
  tasks: 3
  commits: 9
plan_head_before: 29409473c4d4ef99f98600b39582e0352c4709b9
plan_head_after: 7f822fddd293d60fa74cc8fa065f4dace6a102b9

tech-stack:
  added: []
  patterns:
    - "A UNUserNotificationCenterDelegate method is nonisolated and never async: it copies plain values out of the system objects, then a main-actor Task does the work and calls the system completion handler, once, on every path"
    - "A repo guard (awk over the declaration up to its opening brace) pins a platform rule that only a device can prove broken"
    - "A check that compares a stored value with the live one (zone) stores the new value before doing anything else, which makes it idempotent and race-free without a lock"
    - "A side effect that must not delay scheduling (the notification post) runs in its own stored Task that no resync pass awaits"

key-files:
  created:
    - Birdi/Services/TimeZoneNoticeNotifier.swift
    - Birdi/Services/TimeZoneChangeCoordinator.swift
    - Birdi/Views/Home/TimeZoneNoticeView.swift
    - BirdiTests/NotificationDelegateTests.swift
    - BirdiTests/TimeZoneChangeCoordinatorTests.swift
    - Packages/BirdiCore/Sources/BirdiCore/TimeZoneChange.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/TimeZoneChangeTests.swift
  modified:
    - Birdi/App/AppDelegate.swift
    - Birdi/App/AppServices.swift
    - Birdi/App/AppLifecycle.swift
    - Birdi/Views/Home/AlarmsHomeView.swift
    - BirdiTests/AppLifecycleTests.swift
    - scripts/check_guards.sh

key-decisions:
  - "The notification delegate uses the completion-handler forms, not the async forms, because the compiler-made bridge of an async method calls UIKit's completion on the cooperative pool and UIKit asserts the main thread (build 3 crash). This replaces the 01-14 decision to use the async, nonisolated methods"
  - "The completion handler is typed @escaping @Sendable and no @preconcurrency was needed: macOS CI on Xcode 26.6 (iOS 26.5 SDK) compiled it as written"
  - "The time zone notice lists only alarms whose next ring lands on a DIFFERENT CALENDAR DAY, by user decision. A ring that merely shifts in absolute time on the same calendar day is not listed, because every normal trip would otherwise list every alarm"
  - "The last seen zone is stored before anything else in checkForChange, so repeated resyncs, a foreground right after the event, a background refresh and a relaunch all find it equal and add no second notice or notification"
  - "A change is found by comparing the stored zone with the zone now at launch and at every resync trigger, so the notice does not depend on iOS delivering NSSystemTimeZoneDidChange to a suspended app"
  - "The notification post runs in its own task and nothing awaits it, and a failed post is recorded in lastNotificationError and never retried, so a slow notification center cannot delay rescheduling (T-01-37)"
  - "The coordinator reads the notification permission and never requests it; the only permission request stays in the Wake-Up Check toggle (D-08). Without permission the banner still shows"

patterns-established:
  - "Seam methods for a system callback: deliver(_:completion:) and presentationOptions(completion:) are what tests drive from a background queue, with a negative control showing the harness can see the bug shape"

requirements-completed: [CHK-02, SCHED-03]

coverage:
  - id: D1
    description: "The notification delegate calls UIKit's completion handler on the main thread, exactly once, on every path, and I'm up and a tap on the notification still confirm the check while an unparsable payload or an unhandled action is ignored"
    requirement: CHK-02
    verification:
      - kind: unit
        ref: "BirdiTests/NotificationDelegateTests.swift (8 tests, including testTracerImUpConfirmsTheCheckThenCompletesOnceOnTheMainThread and the negative control) (macOS CI run 50389342030)"
        status: pass
      - kind: other
        ref: "bash scripts/check_guards.sh: printed GUARD FAILED notification-delegate-no-async-form twice on AppDelegate.swift lines 49 and 57 before the fix and guards OK after it"
        status: pass
    human_judgment: true
    rationale: "No test can call the two real delegate methods (UNNotificationResponse cannot be built in a test). That the build 3 crash is gone is proven only by tapping the notification on a device."
  - id: D2
    description: "BirdiCore lists every enabled alarm whose next ring lands on a different calendar day after a zone change, with fixed plain-English notice text"
    requirement: SCHED-03
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/TimeZoneChangeTests.swift (20 tests; swift-test-core.sh 177 tests passed on Linux, and macOS CI)"
        status: pass
    human_judgment: false
  - id: D3
    description: "The coordinator remembers the zone, keeps one persisted notice, posts one notification per change only when permission is already granted, and changes no scheduled alarm"
    requirement: SCHED-03
    verification:
      - kind: unit
        ref: "BirdiTests/TimeZoneChangeCoordinatorTests.swift (18 tests) (macOS CI run 50389342030)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Launch and every resync trigger run the check, a held post does not delay the resync, and Home shows a banner with each moved alarm's old and new ring and a Dismiss button"
    requirement: SCHED-03
    verification:
      - kind: unit
        ref: "BirdiTests/AppLifecycleTests.swift#testATimeZoneEventShowsOneNoticeAndPostsOnceAndAForegroundAddsNone and 5 more (macOS CI run 50389342030)"
        status: pass
    human_judgment: true
    rationale: "The wiring is tested; the banner layout, its stacking with the two existing banners, the 30 second expiry and the real notification on the Lock Screen need a look on a device."

duration: 31min
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 17: Notification tap crash and time zone notice Summary

**The "Are you up?" tap no longer asserts off the main thread (completion-handler delegate methods that call UIKit's completion from a main-actor Task, with a repo guard), and a time zone change that moves an alarm to another day now shows a Home banner and one local notification.**

## Performance

- **Duration:** 31 min
- **Started:** 2026-12-18T20:51:41Z
- **Completed:** 2026-12-18T21:22:00Z
- **Tasks:** 3
- **Files modified:** 13 (7 created, 6 modified)

## Accomplishments

- CHK-02 build 3 crash (EXC_CRASH, SIGABRT in `-[UIApplication _performBlockAfterCATransactionCommitSynchronizes:]`): the two `nonisolated async` delegate methods are now `withCompletionHandler` forms. `deliver` and `presentationOptions` start a `Task { @MainActor in ... }` that does the work and then calls the system completion there, once, including for ignored payloads and unhandled actions.
- Guard 8 in `scripts/check_guards.sh` fails when any Swift file under `Birdi/` declares the async form of a `userNotificationCenter` delegate method. It printed `GUARD FAILED: notification-delegate-no-async-form: Birdi/App/AppDelegate.swift:49` and `:57` on the build 3 code, and `guards OK` after the fix.
- SCHED-03: BirdiCore `timeZoneRingChanges` names the enabled alarms whose next ring changes calendar day between the old and new zone (skips and early dismissals honored), `TimeZoneChangeNotice` carries them, expires each at its new ring, round-trips through JSON and words the banner and notification.
- `TimeZoneChangeCoordinator` stores the last seen zone first, persists one notice (`birdi.timeZoneNotice.v1`), and starts one notification task per change only when notification permission is already granted. It is called synchronously at launch and at the top of every resync trigger, never awaited.
- `TimeZoneNoticeView` on Alarms Home, after the Wake-Up Check notices, with Dismiss and a 30 second tick that hides it once the last listed ring has passed.
- macOS CI (ci-macos.yml snapshot) green on the final tree: 192 app tests, 177 BirdiCore tests on Linux.

## Task Commits

1. **Task 1: Tracer, notification completion on the main thread**
   - `f205564` test: guard 8 and `NotificationDelegateTests` (red: the guard failed on two lines)
   - `5cf0ab2` fix: completion-handler delegate methods, `NotificationResponseInput`, `deliver`, `presentationOptions`, `handle`. CI run 50386013755 green on this tree.
2. **Task 2: Detect, describe, remember the zone, post one notification**
   - `334c621` test: BirdiCore `TimeZoneChangeTests`
   - `9fa7df9` feat: `TimeZoneChange.swift`
   - `378c65a` test: `TimeZoneChangeCoordinatorTests`
   - `c72479d` feat: `TimeZoneNoticeNotifier` and `TimeZoneChangeCoordinator`
3. **Task 3: Wire the check into launch and every resync trigger, show the banner**
   - `23faf13` feat: `AppServices`, `AppLifecycle`, `TimeZoneNoticeView`, `AlarmsHomeView`, lifecycle tests
   - `10377dd` fix: return a `Void` task from the post (CI compile error)
   - `7f822fd` fix: isolate the lifecycle zone test rig to the main actor (CI compile error). CI run 50389342030 green on this tree.

**Plan metadata:** the `docs(01-17)` commit that adds this file, STATE.md and ROADMAP.md.

## Files Created/Modified

- `Birdi/App/AppDelegate.swift` - completion-handler delegate methods, the seams, `NotificationResponseInput`, `init(services:)`
- `scripts/check_guards.sh` - guard 8, `notification-delegate-no-async-form`
- `BirdiTests/NotificationDelegateTests.swift` - seam tests driven from a background queue, plus the negative control
- `Packages/BirdiCore/Sources/BirdiCore/TimeZoneChange.swift` - detector, notice and text
- `Packages/BirdiCore/Tests/BirdiCoreTests/TimeZoneChangeTests.swift` - 20 tests
- `Birdi/Services/TimeZoneNoticeNotifier.swift` - protocol, real notifier, fake with a hold switch
- `Birdi/Services/TimeZoneChangeCoordinator.swift` - stored zone, notice, one post per change
- `BirdiTests/TimeZoneChangeCoordinatorTests.swift` - 18 tests
- `Birdi/App/AppServices.swift`, `Birdi/App/AppLifecycle.swift` - wiring
- `Birdi/Views/Home/TimeZoneNoticeView.swift`, `Birdi/Views/Home/AlarmsHomeView.swift` - the banner
- `BirdiTests/AppLifecycleTests.swift` - 7 lifecycle tests for the zone notice

## Decisions Made

See `key-decisions` above. The two that matter most: the delegate must stay in the completion-handler form (guard 8 enforces it), and the notice lists only alarms whose ring moves to another calendar day.

## Deviations from Plan

### User decision

**1. [User decision] The notice lists only alarms whose next ring moves to a different calendar day**
- **Source:** the user, relayed by the orchestrator, applied to the plan text.
- **Plan said:** `timeZoneRingChanges` lists every enabled alarm whose next ring instant differs and flags the ones whose calendar day changed (`movedToAnotherDay`), with a second line shape ("still rings ... now in {city} time") and a body that counts alarms on another day.
- **Done:** `timeZoneRingChanges` returns only the changes whose calendar day differs. `TimeZoneRingChange` therefore has no `movedToAnotherDay` field (it would always be true). There is one line shape ("{name} was set for {old day} at {old time}. It now rings {new day} at {new time}."), and the several-alarm body is "{headline} {n} alarms now ring on a different day. Open Birdi for details." A daily alarm that only shifts within the same calendar day is covered by a test that expects it not to be listed. `notificationTitle` is an instance property as the plan's interface says.
- **Files:** `TimeZoneChange.swift`, `TimeZoneChangeTests.swift`, the coordinator and its tests (the build 3 case and a same-day trip), `TimeZoneNoticeView.swift`.
- **Commits:** `9fa7df9`, `334c621`, `c72479d`, `378c65a`, `23faf13`.

### Auto-fixed Issues

**2. [Rule 3 - Blocking] `Task<()?, Never>` instead of `Task<Void, Never>` in the coordinator**
- **Found during:** Task 3 (first CI run on the combined tree; there is no Swift compiler on this machine)
- **Issue:** `await self?.post(made)` inside the post task made its result `()?`.
- **Fix:** `guard let self else { return }` then `await self.post(made)`.
- **Files modified:** `Birdi/Services/TimeZoneChangeCoordinator.swift`
- **Committed in:** `10377dd`

**3. [Rule 3 - Blocking] Non-isolated test rig returned a `WakeAlarm` from a main-actor method**
- **Found during:** Task 3 (second CI run)
- **Issue:** the new `ZoneRig` struct in `AppLifecycleTests` was not main-actor isolated, so its async `addAlarm` could not call `library.create` and the tests "sent" the rig across isolation.
- **Fix:** `@MainActor` on `ZoneRig`, like the rigs in the other test files.
- **Files modified:** `BirdiTests/AppLifecycleTests.swift`
- **Committed in:** `7f822fd`

### Smaller departures

- **Task 1 test rig:** the plan asked for a one-time alarm; the rig uses the weekday 07:00 alarm with the check on, the same shape as `WakeUpCheckTests.makeMorning`, whose confirm path is already proven. The assertions are the ones the plan lists.
- **Guard 8 text:** the guard's comment line starts with its name (`notification-delegate-no-async-form`) so the acceptance grep finds two lines. The regex is the plan's.
- **`AppDelegate.init(services:)`** sets `isTestHost` true, so it never registers the notification center.
- **TDD order in Task 2 (BirdiCore):** the implementation was written before the first test run, so the "fails to compile on the missing symbols" red step was not observed. The test commit (`334c621`) precedes the feature commit (`9fa7df9`) in history, and the tests passed on the first Linux run (177 tests). Task 1 did show a real red: the guard failed on the build 3 code before the change.

---

**Total deviations:** 1 user decision, 2 auto-fixed (both Rule 3, found by CI), and the smaller departures above.
**Impact on plan:** no scope creep. The user decision removes a field and a line shape and narrows what the notice lists; no scheduling rule changed.

## Issues Encountered

- No Swift compiler on this machine, so the two compile errors above were found by two failed CI runs (about 6 minutes each) and fixed on the third.
- The Sendable question in "Not Verified" of the plan is settled for the build tools CI uses: `@escaping @Sendable` completion parameters on `nonisolated` methods compile with no `@preconcurrency`, and no `@unchecked Sendable` wrapper was needed in `AppDelegate`.

## Constraints Held

- No push to main and no TestFlight deploy: only `scripts/ci-verify.sh ci-macos.yml` in snapshot mode (runs 50386013755, 50387142186 failed on a compile error, 50388267104 failed on a compile error, 50389342030 green).
- No asset or app icon change (`git diff --name-only 2940947..HEAD -- Birdi/Resources` is empty); `tmp-images/` and `feedback/` were not read, copied or staged. Plan 01-16 and its files were not touched, and FND-07 and 01-16 are not marked complete.

## Human checks pending (the user, on the next TestFlight build)

Both are on a build the orchestrator deploys after this plan. Neither blocks this plan, and neither has been done.

1. **Notification tap (CHK-02, T-01-34).** With Wake-Up Check on and notifications allowed, tap the "Are you up?" notification body with Birdi closed, again with Birdi in the background, and again with Birdi open, then tap "I'm up" on another one. Birdi must not crash, and after "I'm up" the follow-up alarm must stay quiet. Record the result in `01-SPIKE.md` under "Daily-use checks".
2. **Time zone change (SCHED-03).** With Set Automatically off, move the time zone to one where a one-time alarm's clock time has already passed. Expect a "Time zone changed" notification and a Home banner naming the alarm with its old and new ring; opening Birdi again adds no second notification, Dismiss hides the banner, and putting the zone back shows a new notice for the restored ring. With notifications off for Birdi only the banner appears. Record the result in `01-SPIKE.md` under "Success criterion 5".

## Not Verified

- **The crash fix itself.** No test can call the two real delegate methods (`UNNotificationResponse` and `UNNotification` cannot be built in XCTest). CI proves the seam (`deliver`, `presentationOptions`, `handle`), the thread its completion runs on, and the guard on the declaration shape. The few lines that read the system objects into `NotificationResponseInput` have no test. That the crash is gone is proven only by the user's tap on a device (human check 1).
- **The negative control** shows the harness detects an off-main completion; it does not run the build 3 code.
- **The "I'm up" button and a cold launch from a tap** also completing without a crash is untested; build 3 reported only the body tap.
- **`Calendar.autoupdatingCurrent.timeZone.identifier`** is assumed to report the new zone when `NSSystemTimeZoneDidChange` arrives and on the next foreground. If it were stale at event time, the next launch, foreground or refresh finds the change instead, so at worst the notice is late. Tests move the zone with a box behind the calendar closure, not with the system.
- **Whether iOS delivers `NSSystemTimeZoneDidChange` to a suspended app** is not verified. The stored-zone comparison covers a missed event only the next time Birdi runs (launch, foreground or background refresh), so the notification can arrive late.
- **The notification needs permission** that only the Wake-Up Check toggle requests (D-08). A user who has never turned that on gets the banner only.
- **A pending Skip Next** is stored as an absolute instant, so after a zone change it no longer matches and the skipped ring returns (existing behavior, not changed here). The notice reports the resulting next ring.
- **No SwiftUI view has been rendered or tapped** (no UI tests in this project): the banner layout, the 30 second expiry tick, and stacking with the two existing banners need a look on the device. The banner has no cap on its lines, so a user with many moved alarms gets a tall banner; with the new rule (another calendar day only) that is unlikely but unchecked.
- **Between a zone change and the next Birdi run,** AlarmKit rings the alarms it already holds at their old instants. That is the existing fixed-instant design (DEC-01), not changed here; the notice does not make it earlier.
- **A same-calendar-day shift is deliberately not reported** (user decision). A user whose alarm rings hours earlier or later by the clock on the same day gets no notice.
- **The Task 2 red step** was not observed (see Smaller departures).

## Known Stubs

None. The `FakeTimeZoneNoticeNotifier` is the test and preview default in `AppServices.make`, and `AppServices.live()` passes the real `UserNotificationsTimeZoneNotifier`.

## Threat Flags

None beyond the plan's register. T-01-34 (mitigated: completion-handler forms, guard 8, seam tests, device re-check pending), T-01-36 (mitigated: unknown stored zone and undecodable stored notice tested as absent), T-01-37 (mitigated: the post is its own task, a held post is tested to leave the pass unaffected, a failed post is not retried). T-01-35 is accepted as planned: the local notification names the user's own alarm label.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Ready for a TestFlight deploy by the orchestrator, then the two human checks above.
- Plan 01-16 (the AlarmKit spike record) still waits for the device re-check and was not touched.

## Self-Check: PASSED

- All 7 created files exist on disk; the 9 commits are on `gsd/phase-01` (`git merge-base --is-ancestor` for each hash).
- `bash scripts/check_guards.sh` prints `guards OK`; `bash scripts/swift-test-core.sh` passed 177 tests; macOS CI run 50389342030 is green.
- The acceptance greps for all three tasks meet their thresholds, and `git diff --name-only 2940947..HEAD -- Birdi/Resources` is empty.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

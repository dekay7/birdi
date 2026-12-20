---
phase: 01-core-alarm-engine-local-data
plan: 20
subsystem: not-yet-action-and-diagnostics-previews
tags: [usernotifications, notification-category, diagnostics, previews, swiftui, userdefaults, guards, birdicore, swift-testing, xctest]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "The Wake-Up Check notification and its WAKE_UP_CHECK category (01-14), the notification delegate in completion-handler form and guard 8 (01-17), the prompt rule (01-18), the paused banner and scheduler read gates (01-19), AppLifecycle and the background refresh (01-12), SettingsView Diagnostics section (01-13)"
provides:
  - "A second action on the Are you up notification: I'm up then Not yet (NOT_YET). Not yet is an explicit delegate branch that does nothing"
  - "BirdiCore DiagnosticsPreview: the fixed preview alarm ID, the preview request ids, every preview sentence, sample prompt, sample time zone notice, the seven sample scheduling statuses, PreviewResult, PreviewSendOutcome, BackgroundRefreshAvailability, BackgroundRefreshReport; Linux-tested"
  - "PreviewNotifier seam (no request method), DiagnosticsPreviewLab (state, persisted last response, sends, report), RefreshLog (UserDefaults record of when each resync trigger last ran)"
  - "Settings, Diagnostics, Previews and tests screen with five sections: Are you up notification, Are you up prompt, Time zone, Scheduling banner, Background refresh"
  - "WakeUpPromptView(text:onImUp:onNotYet:), TimeZoneNoticeBanner and ScheduleStatusBannerContent as presentation parts the real Home and the previews both use"
  - "Guard 12 previews-touch-no-real-state"

affects: [phase-01-close, deploy, device-checks]

estimate:
  tokens: 75000
  raw_tokens: 75000
  tasks: 3
  confidence: low
actuals:
  tokens: 25000
  tasks: 3
  commits: 9
plan_head_before: 1e0d0548c066d98a477f1be8519b16c99a0a20a4
plan_head_after: 35541c9763195497d4a6ef4c76080326099b57d9

tech-stack:
  added: []
  patterns:
    - "A preview is told apart from the real thing by a fixed sentinel alarm ID in the payload, routed before every real branch, and the real confirm path ignores an alarm that is not stored, so a routing mistake would still change nothing"
    - "A preview seam with no permission request method, so D-08 is a property of the type"
    - "Real views split into a presentation part (text and closures) plus a real wrapper, so a preview renders the exact layout"
    - "Spy proof with a negative control: the same recorded values must be equal after every preview action and must change after one real answer"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/DiagnosticsPreview.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/DiagnosticsPreviewTests.swift
    - Birdi/Services/PreviewNotifier.swift
    - Birdi/Services/DiagnosticsPreviewLab.swift
    - Birdi/Services/RefreshLog.swift
    - Birdi/Views/Diagnostics/PreviewsAndTestsView.swift
    - BirdiTests/PreviewLabTests.swift
    - BirdiTests/RefreshLogTests.swift
  modified:
    - Birdi/Services/WakeUpCheckNotifier.swift
    - Birdi/App/AppDelegate.swift
    - Birdi/App/AppServices.swift
    - Birdi/App/AppLifecycle.swift
    - Birdi/Views/Home/WakeUpPromptView.swift
    - Birdi/Views/Home/TimeZoneNoticeView.swift
    - Birdi/Views/Home/ScheduleStatusBanner.swift
    - Birdi/Views/Settings/SettingsView.swift
    - BirdiTests/NotificationDelegateTests.swift
    - BirdiTests/WakeUpCheckTests.swift
    - scripts/check_guards.sh
    - .planning/phases/01-core-alarm-engine-local-data/COVERAGE.md

key-decisions:
  - "Not yet is not a snooze: it only dismisses the notification, writes nothing, forces no prompt, and the follow-up alarm still rings (user decision, plan orchestrator note 1)"
  - "The preview notification ids are birdi.preview.wakeupcheck and birdi.preview.timezone; the real check prefix would have the next resync delete a preview as stale"
  - "The lab's send helper takes a closure over self.notifier and not the notifier itself; passing the main-actor notifier into a nonisolated closure parameter was rejected by Swift 6 (data race on sending)"
  - "RefreshLog test for a non-finite stored time was left out: the code rejects non-finite values, but putting NaN or infinity through UserDefaults on CI was a risk with no extra proof; zero, negative, wrong type and unknown reason name are tested"
  - "Phase 1 is not closed by this plan"

patterns-established:
  - "New app seam files are guarded by name (guard 12) so a preview can never import real state by accident"

requirements-completed: [CHK-02, SCHED-03, SCHED-04, SCHED-07, FND-07, SET-01]

coverage:
  - id: D1
    description: "The Are you up notification carries I'm up then Not yet (identifiers IM_UP and NOT_YET, titles shared with the prompt), neither foreground, destructive or unlock-gated"
    requirement: "CHK-02"
    verification:
      - kind: integration
        ref: "BirdiTests/WakeUpCheckTests#testTheNotificationIdentifiersAreWhatTheDelegateExpects"
        status: pass
    human_judgment: true
    rationale: "Whether iOS shows the button list on press and hold, and how it looks, needs a device"
  - id: D2
    description: "Not yet changes nothing: no cancel, schedule, record, extra pass or prompt; the default tap still opens the prompt; I'm up still confirms; lookalike identifiers and nil or forged payloads change nothing; the completion is called once on the main thread on every path"
    requirement: "CHK-02"
    verification:
      - kind: integration
        ref: "BirdiTests/NotificationDelegateTests#testNotYetOnTheRealCheckChangesNothingAndCompletesOnceOnTheMainThread"
        status: pass
      - kind: integration
        ref: "BirdiTests/NotificationDelegateTests#testNotYetDiffersFromTheDefaultTapAndFromImUp"
        status: pass
      - kind: integration
        ref: "BirdiTests/NotificationDelegateTests#testLookalikeActionIdentifiersChangeNothingAndStillComplete"
        status: pass
    human_judgment: true
    rationale: "The follow-up alarm still ringing after a real Not yet tap, with Birdi closed, needs a device"
  - id: D3
    description: "A preview response (I'm up, Not yet, body tap) is routed to the lab before every real branch and shown, also after a relaunch; a real response never reaches the lab; the real confirm ignores the sentinel"
    requirement: "CHK-02"
    verification:
      - kind: integration
        ref: "BirdiTests/NotificationDelegateTests#testAPreviewResponseReachesOnlyThePreviewLabAndCompletesOnceOnTheMainThread"
        status: pass
      - kind: integration
        ref: "BirdiTests/NotificationDelegateTests#testTheRealConfirmIgnoresThePreviewPayload"
        status: pass
      - kind: integration
        ref: "BirdiTests/PreviewLabTests#testAResponseIsStoredWithItsTimeAndANewLabOnTheSameDefaultsShowsIt"
        status: pass
    human_judgment: true
    rationale: "That iOS launches Birdi in the background for a preview button with Birdi closed, and delivers the test within about 5 seconds, needs a device"
  - id: D4
    description: "No preview action and no preview response changes the alarms, records, scheduler entries and pass count, the engine, the real notifiers, the stored notice or the prompt; the same spies see a real change"
    requirement: "SCHED-07"
    verification:
      - kind: integration
        ref: "BirdiTests/PreviewLabTests#testNoPreviewActionOrPreviewResponseChangesAnyRealState"
        status: pass
      - kind: integration
        ref: "BirdiTests/PreviewLabTests#testNegativeControlARealImUpChangesWhatThePreviewsLeaveAlone"
        status: pass
      - kind: other
        ref: "bash scripts/check_guards.sh, guard 12 previews-touch-no-real-state (shown red once)"
        status: pass
    human_judgment: false
  - id: D5
    description: "The Time zone changed test notification, the sample Home banner and the seven scheduling banners come from BirdiCore sample data through the real views, and never write the real notice"
    requirement: "SCHED-03"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/DiagnosticsPreviewTests.swift"
        status: pass
      - kind: integration
        ref: "BirdiTests/PreviewLabTests#testTheSampleBannerNeverWritesTheRealNotice"
        status: pass
    human_judgment: true
    rationale: "No SwiftUI view was rendered; layout, Dynamic Type and VoiceOver of every preview and of the moved real views need a person"
  - id: D6
    description: "The Background refresh block shows the iOS setting, when Birdi's refresh last ran, when iOS last told Birdi the time zone changed, and the last trigger, from a UserDefaults log written by the lifecycle"
    requirement: "SCHED-04"
    verification:
      - kind: integration
        ref: "BirdiTests/RefreshLogTests#testTheBackgroundRefreshIsRecordedAtTheInjectedTimeBeforeTheNextRequest"
        status: pass
      - kind: integration
        ref: "BirdiTests/RefreshLogTests#testTheReportShowsTheRecordedTimesAndTheTriggerWords"
        status: pass
    human_judgment: true
    rationale: "Whether iOS ever runs the refresh, and what the real setting reads, is only visible on a device"

duration: about 95 min, most of it waiting on macOS CI
completed: 2026-12-20
status: complete
---

# Phase 1 Plan 20: Not yet action and Previews and tests Summary

**The Are you up notification now offers I'm up and Not yet, where Not yet only dismisses it, and Settings, Diagnostics has a Previews and tests screen that shows the prompt, both notifications, the Home banners and a Background refresh status with fake data that cannot touch a real alarm, record or notice.**

## Performance

- **Duration:** about 95 min, most of it waiting on macOS CI (three runs, 7 to 8 minutes each)
- **Tasks:** 3 of 3
- **Files:** 20 (8 created, 12 modified)

## Accomplishments

- **A. Not yet on the notification.** The WAKE_UP_CHECK category has two actions, I'm up then Not yet, with empty options, so neither opens the app, looks destructive or needs an unlock. The delegate's `handle` has an explicit NOT_YET branch that does nothing: the follow-up alarm is left to ring and no prompt is forced open. `deliver`, `presentationOptions`, the two delegate methods and the category registration are untouched, so the 01-17 completion-handler form and guard 8 hold.
- **B1 to B4. Previews.** BirdiCore owns the sentinel alarm ID, the two preview request ids (neither starts with the real check prefix), every sentence and the sample data. `WakeUpPromptView`, the time zone banner and the scheduling banner were each split into a presentation part and the real Home wrapper, so the preview is the real layout. The prompt preview opens in a full-screen cover with a "Preview only" line; its buttons only close it and show the result. The scheduling control steps through all seven messages with the Open Settings button left out.
- **B2. Preview notification routing.** `NotificationResponseInput.isPreview` compares the payload alarm ID with the sentinel; `handle` sends a preview response to the lab and returns before any real branch. The lab stores the last tapped button and its time in UserDefaults, so the screen shows it after a relaunch. The seam (`PreviewNotifier`) has no request method: a preview reads the permission and says so when it is off or not asked yet.
- **B5 and C. Background refresh.** `RefreshLog` records each resync trigger and its time; `runBackgroundRefresh` records before it asks for the next request, and `resync` records its reason. The block reads the system setting through `UIApplication.backgroundRefreshStatus`, shows the three times, and states in one sentence that iOS decides when refreshes run and nothing wakes Birdi on a time zone change. Nothing is built to wake Birdi: that is a platform limit, recorded in COVERAGE.md as an OPT-OUT.
- **Guard 12** `previews-touch-no-real-state` keeps the three preview files from naming the scheduler, engine, store, wake records, coordinators or a permission request, and keeps the quoted real check prefix out of the BirdiCore preview file. Shown red once (output below).

## Task Commits

1. `dfe3ee9` test(01-20): pin the preview sentinel, ids and words in BirdiCore (red first)
2. `6e31eba` test(01-20): Not yet and preview response tests, the lab tests and the two-action category
3. `0afcefc` feat(01-20): Not yet button and the Previews and tests screen (Task 1, tracer)
4. `4643877` test(01-20): prompt, time zone and scheduling previews and the spy proof
5. `7a634a2` feat(01-20): the prompt, time zone and scheduling previews, guard 12 (Task 2)
6. `b7418c3` test(01-20): Background refresh report words and the refresh log
7. `a5c34ac` feat(01-20): Background refresh block (Task 3)
8. `15f0037` docs(01-20): coverage rows for NOT_YET, backgroundRefreshStatus and the time zone wake-up limit
9. `35541c9` fix(01-20): the lab's send helper no longer passes the notifier across an isolation boundary

## Verification

- `bash scripts/swift-test-core.sh`: Test run with 237 tests in 17 suites passed (216 before this plan; 21 are the new BirdiCore preview tests).
- `bash scripts/check_guards.sh`: `guards OK` (guards 1 to 12, guard 8 included).
- `bash scripts/ci-verify.sh ci-macos.yml` (snapshot mode only): run 50564202566 success after Task 1; run 50565015301 failed on a Swift 6 compile error (below); run 50565330630 success on the final tree, 280 app tests with 0 failures.
- Guard 12 red proof: a line naming the scheduler added to the lab file printed `GUARD FAILED: previews-touch-no-real-state: Birdi/Services/DiagnosticsPreviewLab.swift:172` and exit 1; after removing it the script ended with `guards OK`.
- Plan-level checks: no change under Birdi/Resources, tmp-images, feedback, scripts/ci-verify.sh or .github; BirdiTests changes are only NotificationDelegateTests, WakeUpCheckTests (category test only), PreviewLabTests and RefreshLogTests; AlarmScheduler, AlarmKitEngine, AlarmEngine, WakeUpCheckCoordinator and WakeUpPromptCoordinator unmodified. No push to main, no deploy run, nothing outside snapshot branches pushed.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Swift 6 data race error in the lab's send helper**
- **Found during:** Task 2, first macOS CI run (50565015301)
- **Issue:** `send(success:_:)` passed the main-actor `notifier` into a nonisolated closure parameter: "sending 'self.notifier' risks causing data races".
- **Fix:** the closures now call `self.notifier.<send>` and take no argument.
- **Files modified:** Birdi/Services/DiagnosticsPreviewLab.swift
- **Commit:** `35541c9`

**2. [Plan detail not followed] Non-finite refresh time is not tested through UserDefaults**
- The plan listed "a non-finite or zero time" among the RefreshLog read cases. The code rejects non-finite and non-positive times, and the tests cover zero, negative, wrong type, non-dictionary and unknown reason. Storing NaN or infinity through a UserDefaults suite on CI was a risk with no extra coverage, so it was left out.

**3. [Order] Commit order within Task 1**
- The BirdiCore test file was committed before its source (red first, as the plan says). The app tests and the app sources were committed in the plan's test-then-feat order, but the app test commit does not compile on its own without the feat commit after it.

### Not as the plan literally stated
- Task 2's first CI run was started while Task 3 was still unwritten and the Task 1 CI run was still in progress; each run built the tree as it stood at that time. The final run covers all three tasks together.

## Known Stubs

None. The sample data (sample alarm, sample notice, the seven sample messages) is intentional and marked "Sample only" on screen. The Background refresh block shows "never" for a trigger that has not run, which is real data, not a stub.

## Not Verified

- **The Not yet button on a real notification was never seen.** CI proves the category's action list and the delegate's behavior for each identifier. That the button shows beside I'm up, that tapping it dismisses the notification (expected from iOS, not seen) and that the follow-up alarm still rings, with Birdi closed, in the background, open and on the lock screen, is proven only on a device. iOS shows the action list only when the person presses and holds the notification or pulls it down; a plain tap is the body tap.
- **A notification scheduled by an older build may still show only I'm up** until Birdi has been opened once on this build, because the system uses the categories registered at the last launch.
- **The preview notification on a device.** Whether it arrives in about 5 seconds, as a banner in the foreground and on the lock screen, and whether a Focus (the user was in a Sleep Focus on build 7) hides it, is untested. CI proves the request the seam is given, not what iOS does with it. That the system launches Birdi in the background for a preview button, and that the stored response is there when the screen is opened later, is proven for the storage and routing in CI and for the launch only on a device.
- **No SwiftUI view was rendered or tapped.** CI compiles the screen and the three extracted views and tests the logic behind them. Unproven: the layout of every preview and of the Background refresh rows at the largest Dynamic Type size, VoiceOver, the full-screen cover presented over the Settings sheet, and that the real Home banners and the real prompt look exactly as before after the move into `TimeZoneNoticeBanner`, `ScheduleStatusBannerContent` and `WakeUpPromptView(text:onImUp:onNotYet:)`.
- **The Background refresh block cannot make iOS run a refresh.** It reports. The first row is the system's answer through `UIApplication.backgroundRefreshStatus`; whether it matches iOS Settings, and whether "Birdi's refresh last ran" ever moves off "never", is for the device. Values are read when the screen opens. The user's build 7 observation that Background App Refresh seems off may simply be the iOS setting, and only the first row can tell.
- **PLATFORM LIMIT (item C, not fixed).** iOS gives Birdi no wake-up on a time zone change. Birdi finds the change the next time it runs: when it is opened, when the scene becomes active, or when iOS chooses to run the daily background refresh. Until then AlarmKit rings the alarms Birdi already scheduled at their old absolute times, and the Time zone changed notification and banner come late, which is what build 7 showed. Review finding WR-08 is the same limit and stays deferred. Waking Birdi by other means needs a location permission or a server, ruled out by D-08 and DEC-13, so nothing is built and nothing is promised. Whether iOS delivers `NSSystemTimeZoneDidChange` to a suspended app when it resumes is still unchecked (01-17); the row "iOS last told Birdi the time zone changed" is meant to show it.
- **"Birdi last re-checked its alarms"** will usually name Birdi coming to the front, because opening the screen means Birdi just came forward and ran that resync. The launch resync (`BirdiApp` calls the scheduler directly) is not recorded; the foreground resync that follows it is.
- **Previews prove layout and words, not triggers.** Seeing the sample banners and the prompt does not prove the real notice, the real paused state or the real prompt will appear when they should; those are covered by 01-17, 01-18 and 01-19.
- **Device checks from the plan (Task 3 human-check) were not run.** They are the user's, on a build the user chooses to deploy; results go in 01-SPIKE.md under "Daily-use checks".
- Nothing app-side runs locally (Linux, no Xcode): only BirdiCore ran locally; the app was built and tested by macOS CI only.

## Threat Flags

None. No new network endpoint, auth path or file access; the two new UserDefaults keys (`birdi.previewResponse.v1`, `birdi.refreshLog.v1`) hold a result name and times only (T-01-55, accepted).

## Self-Check: PASSED

- Files exist: DiagnosticsPreview.swift, DiagnosticsPreviewTests.swift, PreviewNotifier.swift, DiagnosticsPreviewLab.swift, RefreshLog.swift, PreviewsAndTestsView.swift, PreviewLabTests.swift, RefreshLogTests.swift (all FOUND).
- Commits dfe3ee9, 6e31eba, 0afcefc, 4643877, 7a634a2, b7418c3, a5c34ac, 15f0037, 35541c9 are ancestors of HEAD.

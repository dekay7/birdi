---
phase: 01-core-alarm-engine-local-data
plan: 12
subsystem: app-shell
tags: [swiftui, swiftdata, observation, backgroundtasks, alarmkit, xctest, macos-ci]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "AlarmScheduler, AlarmLibrary, AlarmEngine, FakeAlarmEngine, AlarmKitEngine, ScheduledOccurrenceStore, DeviceSettings (01-09); AlarmEventRecorder (01-11); WakeAlarm, BirdiModelContainer (01-07); AlarmDraft, SoundCatalog (01-01, 01-04)"
provides:
  - "AppServices: composition root (container, settings, catalog, scheduler, library, recorder) with live(), forTestHost() and make(engine:inMemory:defaults:isPad:catalog:now:calendar:); installs the wake-history recorder and keeps it alive"
  - "AppLifecycle: NSSystemTimeZoneDidChange, NSCalendarDayChanged and scene-phase resync triggers, BGAppRefreshTask request about 12 hours out, runBackgroundRefresh, lastResyncReason"
  - "BirdiApp: real app entry with NavigationStack, environment injection, launch resync and the .backgroundTask(.appRefresh) handler"
  - "AlarmsHomeView, AlarmRowView, ScheduleStatusBanner, AlarmEditorView (create or edit, Schedule section, Delete Alarm)"
  - "AlarmListKey and alarmListOrder in BirdiCore (Linux-tested)"
affects: [01-13, 01-14, 01-15, 01-16]

estimate:
  tokens: 65000
  raw_tokens: 65000
  tasks: 3
  confidence: low
actuals:
  tokens: 10285
  tasks: 3
  commits: 5
plan_head_before: 6b9ccb00e7860d7442e6c31cf711db3e6b497e2a
plan_head_after: 37d6831a14bb844bf99709ba88ad6d654253ae27

tech-stack:
  added: []
  patterns:
    - "One composition root built from injected parts: live() for the app, make(...) for tests and previews, forTestHost() so a hosted XCTest run never touches the real engine or store"
    - "Views read services through the SwiftUI environment and call the library; they never touch the scheduler directly except to read state for the banner"
    - "The editor edits a detached AlarmDraft and compares the validated draft with the validated draft it opened with, so a no-change Save writes nothing"
    - "Lifecycle triggers record a reason, start one resync Task and expose it, so tests await the resync instead of sleeping"

key-files:
  created:
    - Birdi/App/AppServices.swift
    - Birdi/App/AppLifecycle.swift
    - Birdi/Views/Home/AlarmsHomeView.swift
    - Birdi/Views/Home/AlarmRowView.swift
    - Birdi/Views/Home/ScheduleStatusBanner.swift
    - Birdi/Views/Editor/AlarmEditorView.swift
    - Packages/BirdiCore/Sources/BirdiCore/AlarmListOrder.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/AlarmListOrderTests.swift
    - BirdiTests/AppServicesTests.swift
    - BirdiTests/AppLifecycleTests.swift
  modified:
    - Birdi/App/BirdiApp.swift

key-decisions:
  - "A Save in the editor with no change does nothing: the validated draft is compared with the validated draft the sheet opened with, and update is skipped when they are equal. This keeps a pending Skip Next and the scheduled set intact, and a background change (a one-time alarm that disabled itself) is never overwritten by an untouched Save."
  - "The background refresh handler submits the next request before it resyncs, so the chain of daily refreshes survives a run the system cuts short."
  - "AppServices opens SwiftData from disk, and if that fails it keeps going from memory and sets storageProblem; Home shows a banner line for it, so alarms still ring but the user is told they will not be kept."
  - "When an XCTest bundle hosts the app, BirdiApp builds AppServices.forTestHost() (fake engine, in-memory store, throwaway defaults) instead of live()."

patterns-established:
  - "Banner shows one message at a time in priority order: denied, ring off, limit, scheduling error, storage"
  - "AppLifecycle test rig: private NotificationCenter, fixed now, a recording RefreshSubmitter, FakeAlarmEngine"

requirements-completed: [HOME-01, EDIT-01, SCHED-03, SCHED-04, SCHED-07]

coverage:
  - id: D1
    description: "Creating the default alarm through the library saves one alarm (7:00, Monday to Friday) and schedules 10 fixed alarms recorded in the store; the editor's Save path (create) is this call"
    requirement: EDIT-01
    verification:
      - kind: unit
        ref: "BirdiTests/AppServicesTests.swift#testTracerCreatingTheDefaultAlarmSavesOneAlarmAndSchedulesTen (macOS CI run 50347950295)"
        status: pass
    human_judgment: false
  - id: D2
    description: "Saving an unchanged alarm schedules and cancels nothing; deleting an alarm removes it and cancels its occurrences"
    requirement: HOME-01
    verification:
      - kind: unit
        ref: "AppServicesTests.swift#testSavingAnUnchangedAlarmThroughTheLibrarySchedulesAndCancelsNothing, #testDeletingAnAlarmRemovesItAndCancelsItsOccurrences (run 50347950295)"
        status: pass
    human_judgment: false
  - id: D3
    description: "The composition root installs the wake-history recorder on the scheduler and keeps it alive; the bundled sounds.json loads and a missing manifest falls back to an empty catalog"
    requirement: HOME-01
    verification:
      - kind: unit
        ref: "AppServicesTests.swift#testTheWakeHistoryRecorderIsInstalledAndKeptAlive, #testBundledCatalogLoadsTheShippedTones, #testAMissingManifestFallsBackToAnEmptyCatalog (run 50347950295)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Home order is hour, minute, label ignoring case, then id; toggling never reorders; two alarms at one time stay two rows; an empty list stays empty"
    requirement: HOME-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmListOrderTests.swift (7 tests, Linux swift-test-core.sh and macOS CI run 50347950295)"
        status: pass
    human_judgment: false
  - id: D5
    description: "A time zone change, a day change, returning to the foreground and the background refresh each resync with their own reason; going to the background submits a refresh request 12 hours out; the refresh identifier is the bundle id plus .refresh and is in BGTaskSchedulerPermittedIdentifiers"
    requirement: SCHED-03
    verification:
      - kind: unit
        ref: "BirdiTests/AppLifecycleTests.swift (10 tests, run 50347950295)"
        status: pass
    human_judgment: false
  - id: D6
    description: "Whether iOS actually runs the background refresh, and whether an unopened app still has alarms in the window several days later"
    requirement: SCHED-04
    verification: []
    human_judgment: true
    rationale: "iOS decides if and when a BGAppRefreshTask runs; CI proves only that the request is submitted and the handler resyncs. Needs the multi-day device check in plan 01-16."
  - id: D7
    description: "The denied-authorization banner, the ring-off note, the limit note and the Open Settings button actually appear, read correctly and disappear when the state returns"
    requirement: SCHED-07
    verification: []
    human_judgment: true
    rationale: "The views compile and the scheduler state they read is unit tested (plan 01-09), but no test renders the banner or taps Open Settings. Needs a look on the TestFlight build."
  - id: D8
    description: "Add, edit, toggle, swipe-delete and the editor sheet behave and look right on a device: day buttons, time picker, sheet dismissal, permission prompt on the first Save"
    requirement: EDIT-01
    verification: []
    human_judgment: true
    rationale: "There are no UI tests. The SwiftUI views were compiled by CI but never run or seen."

duration: about 17 min wall clock (two macOS CI runs of about 8 and 5 min ran in parallel with the work)
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 12: App Services, Alarms Home, Editor and Resync Triggers Summary

**A composition root that wires the scheduler, library and wake-history recorder, a SwiftUI Alarms Home and editor that add, edit, toggle and delete real alarms, a banner that says why alarms might not ring, and every resync trigger including the daily BGAppRefreshTask, with 17 new app tests and 7 new BirdiCore tests green in macOS CI.**

## Performance

- **Duration:** about 17 min wall clock (about 17:09 to 17:25 UTC)
- **Tasks:** 3 (1 tracer, 2 TDD)
- **Files:** 10 created, 1 modified (`BirdiApp.swift`)
- **CI:** tracer green on run 50347404651 (first attempt); all three tasks green on run 50347950295 (first attempt): BirdiCore 157 tests, BirdiShared 28, app 84 (17 new)
- **Local:** `bash scripts/swift-test-core.sh` passed (157 tests, 7 new); `bash scripts/check_guards.sh` printed `guards OK`

## Accomplishments

- `AppServices` as specified, plus `forTestHost()`. It builds the container from `BirdiModelContainer.make`, uses the container's `mainContext` for the scheduler, library and recorder (so `@Query` sees every change at once), decodes the bundled `sounds.json` (empty catalog if missing), constructs `AlarmEventRecorder` and calls `install(on:library:)`. It stores the recorder, which closes the 01-11 handoff: the scheduler's hooks hold the recorder, the recorder holds the library weakly, and `AppServices` holds all three.
- `BirdiApp` now holds the services and an `AppLifecycle`, injects both the environment and `.modelContainer`, and on first appearance calls `lifecycle.start()`, `scheduler.startObserving()` and `resyncAll(reason: .launch)`. That closes the 01-09 handoff: the real scheduler is constructed and observing at launch.
- `AlarmEditorView` (create or edit): a Form sheet with a Schedule section (hour and minute `DatePicker`, seven Sunday-first day buttons with full-name accessibility labels, label field, Enabled toggle, footer "No days selected means a one-time alarm"), Cancel, Save, and for an existing alarm a Delete Alarm button with a confirmation. A new alarm starts from `AlarmDraft.newAlarm()`.
- `AlarmsHomeView` with a `@Query` list ordered by `alarmListOrder`, rows through `AlarmRowView` (time, repeat summary, label, a toggle that calls `library.setEnabled`), swipe to delete, a + toolbar button, an empty-state overlay and `ScheduleStatusBanner` pinned above the list.
- `ScheduleStatusBanner` shows one message in priority order: denied authorization (the exact copy from the plan, with Open Settings), Ring Alarms on This Device off, limit reached, another scheduling error, and a storage problem.
- `AlarmListKey` and `alarmListOrder` in BirdiCore, with 7 Swift Testing tests run on Linux.
- `AppLifecycle`: observers for `NSSystemTimeZoneDidChange` and `NSCalendarDayChanged`, `handleScenePhase` (`.active` resyncs, `.background` submits the next request), `scheduleNextRefresh` (`BGAppRefreshTaskRequest`, `earliestBeginDate` now + 12 h, errors logged with `os.Logger`), `runBackgroundRefresh`, and `.backgroundTask(.appRefresh(...))` in `BirdiApp`.

## Task Commits

1. **Task 1 (tracer): add an alarm in the editor, see it on Home, have it scheduled**
   - `ae9877b` feat (AppServices, BirdiApp, Home list, editor, 7 AppServices tests)
2. **Task 2 (TDD): rows, ordering, banner**
   - `7c9696c` test (RED, 7 BirdiCore ordering tests)
   - `8a2a355` feat (GREEN, `AlarmListOrder.swift`)
   - `44c87b3` feat (`AlarmRowView`, `ScheduleStatusBanner`, Home wiring)
3. **Task 3 (TDD): resync triggers**
   - `37d6831` feat (`AppLifecycle`, `BirdiApp` wiring, 10 lifecycle tests)

**Plan metadata:** the `docs(01-12)` commit that follows this file.

## Decisions Made

- **A Save with no change writes nothing.** The editor keeps the validated draft it opened with and calls `library.update` only when the validated draft differs. This is stronger than the plan's "equal validated draft, resync does nothing": it also leaves a pending Skip Next in place (the library's `update` always clears a skip) and cannot overwrite a background change such as a one-time alarm that switched itself off while the sheet was open.
- **The next background refresh is requested before the resync runs**, not after, so a run that the system cuts short still leaves a request queued.
- **Storage failure keeps the app usable.** If the on-disk container cannot be opened, `AppServices` falls back to an in-memory container and sets `storageProblem`; the banner tells the user. The alternative, crashing on launch, would leave a user with alarms unable to ring.
- **A hosted test run gets fake services.** `BirdiApp` checks for `XCTestConfigurationFilePath` and uses `AppServices.forTestHost()`, so the unit tests, which run inside the app, never construct `AlarmKitEngine` or write the simulator's saved alarms.
- **Scheduler and library use `container.mainContext`**, the same context the views' `@Query` reads, rather than a second `ModelContext`.

## Deviations from Plan

### Auto-fixed Issues

None needed fixing: no build or test failure occurred in either CI run.

### Other departures from the plan text

- **[Rule 2 - Missing critical functionality] Storage fallback and its banner line**, and a banner line for `ResyncIssue.engine`. The plan's banner lists denied, ring off and limit only. The prohibition "MUST NOT fail silently when alarms cannot be scheduled" also covers an engine error and a lost store, so both get a short message. Files: `AppServices.swift`, `ScheduleStatusBanner.swift`. Commits `ae9877b`, `44c87b3`.
- **[Rule 2 - Missing critical functionality] Test-host guard in `BirdiApp`** (`AppServices.forTestHost()`), described above. Commits `ae9877b`.
- **Delete Alarm asks for confirmation** in the editor (the plan says only that the button calls `library.delete`). Swipe-to-delete on Home deletes immediately, as iOS lists do.
- **`AppServices.make` has extra defaulted parameters** (`catalog`, `now`, `calendar`) beyond the interface in the plan, so tests can fix the clock. The signature in the plan still works unchanged.
- **`AppLifecycle.init` has extra defaulted parameters** (`now`, `submitRefresh`), and the class adds `stop()`, `runBackgroundRefresh()`, `resync(_:)` and `lastResyncTask`, for tests and the background handler.
- **TDD RED for Task 3 was not committed separately.** The tests need the app target, so they cannot run on Linux, and a RED macOS run costs about 10 minutes. Tests and implementation went into one commit, and the only CI evidence is the GREEN run. Task 2's RED commit `7c9696c` was made and fails to compile on Linux by construction (the symbols did not exist), as in plans 01-09 and 01-11.
- **The one-line time-picker binding builds the date with `Calendar.current.date(bySettingHour:...)` on today**, not by composing `DateComponents` with a missing year, to avoid any date-zero oddities.

**Total deviations:** 0 auto-fixed bugs, 2 missing-critical additions, plus the departures above.
**Impact:** None on later plans. `AppServices` exposes the interface the plan promised (container, settings, catalog, scheduler, library, `live()`, `make`), with `recorder` and `storageProblem` added.

## Authentication Gates

None.

## Issues Encountered

None. Both CI runs were green on the first attempt. `scripts/ci-verify.sh` ran in snapshot mode only; nothing was pushed to `main`.

## Known Stubs

None. The Home empty state and banner strings are real UI copy, not placeholders.

## Threat Flags

None. T-01-23 is mitigated: the editor passes `draft.validated()` to `create` and `update`, and both apply it again through `WakeAlarm.apply`. T-01-24 is mitigated: launch, foreground, edit (in the library), time zone, day change and background refresh all call the single-flight `resyncAll`, and the banner reports denied, ring-off, limit and engine problems. T-01-SC: no package installs. No new network, auth or file-access surface.

## Not Verified

- **No SwiftUI view has been rendered or tapped.** CI compiled them and nothing more. Layout, the day buttons inside a Form row (plain button style so the seven taps stay separate), the time picker, sheet dismissal after Save, the toggle sitting beside a tappable row, swipe delete, the banner pinned with `safeAreaInset`, and the large-title behaviour all need a look on the TestFlight build.
- **`BGAppRefreshTask` has never run.** Tests inject a recording submitter, because the simulator refuses requests. Whether iOS grants refreshes at all, and the multi-day unopened-app check (success criterion 5), belong to plan 01-16.
- **Nothing has touched real AlarmKit** (permission prompt on the first Save, a real alarm ringing, the real alarm limit). `AlarmKitEngine` still only compiles in CI.
- **The Ring Alarms on This Device switch has no screen yet.** The banner tells the user to turn it on "in Settings", but the Settings screen is another plan's work.
- **The NSCalendarDayChanged and time zone notifications were only posted by the tests.** Real delivery while the app is suspended is up to iOS; the foreground resync covers the gap.
- Nothing app-side was built or run locally (Linux, no Xcode).

## Edge cases worth knowing (not covered by the plan)

- At launch both `.task` (`.launch`) and the first `.active` scene phase (`.foreground`) ask for a resync. Single-flight coalesces them into at most two passes; the second changes nothing.
- The `.task` in `BirdiApp` is attached to the window content, so it runs again if that view is ever recreated. `start()` and `startObserving()` ignore repeat calls and a repeat resync is harmless.
- Deleting an alarm while its editor sheet is open (from another path) leaves the sheet holding a deleted model. Home is the only way into the editor today, so this cannot happen yet.
- The first Save creates the alarm, then waits for the permission prompt before dismissing, so the sheet stays up behind the system dialog. If the user denies, the alarm is saved, nothing is scheduled and the Home banner appears.
- The time displayed uses `Calendar.current` and today's date, so a DST day shows the same clock time the editor shows. The scheduled fire time comes from BirdiCore, not from this display.

## User Setup Required

None.

## Next Phase Readiness

- Plan 01-13 can add the next-alarm card and the Skip Next, Undo and I'm Up actions to `AlarmsHomeView`; `services.library` already has `skipNext`, `undoSkip` and `imUp`. Home currently has no card.
- Plan 01-14 flips `scheduler.includeWakeUpChecks` and adds the Wake-Up Check section to the editor; the editor has only the Schedule section and the Delete button.
- Plan 01-15 can set `scheduler.orphanExclusions` from `AppServices`. It is untouched by this plan.
- Plan 01-16's device session should cover the items under Not Verified, especially the first-Save permission prompt and the multi-day unopened-app check.

## Self-Check: PASSED

- All ten created files exist and `Birdi/App/BirdiApp.swift` is modified; commits `ae9877b`, `7c9696c`, `8a2a355`, `44c87b3` and `37d6831` are ancestors of HEAD; `git rev-list --count 6b9ccb0..HEAD` gave 5 before this file.
- All `<acceptance_criteria>` greps pass (`AlarmDraft.newAlarm()` 1, `library.create|update` 2, `resyncAll(reason: .launch)` 1, banner copy 1, `openSettingsURLString` 1, `alarmListOrder` 1, `NSSystemTimeZoneDidChange` 1, `NSCalendarDayChanged` 1, `appRefresh` 1, `BGAppRefreshTaskRequest` 2), `check_guards.sh` prints `guards OK`, and `ci-verify.sh ci-macos.yml` printed "success run 50347950295".

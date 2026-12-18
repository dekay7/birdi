---
phase: 01-core-alarm-engine-local-data
plan: 13
subsystem: home-settings-editor-ui
tags: [swiftui, observation, timelineview, swipeactions, alarmkit, xctest, macos-ci]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "nextAlarmSummary, canSkipNext, isImUpAvailable (01-03); AlarmLibrary skipNext, undoSkip, imUp (01-11); AlarmEventRecorder (01-11); AppServices, AlarmsHomeView, AlarmEditorView, ScheduleStatusBanner (01-12); LabRegistry, AlarmKitLab, AlarmKitLabView (01-15); AlarmScheduler.orphanExclusions, DeviceSettings (01-09); SunriseConfig, AudioConfig, SoundCatalog, PreAlarmLoop (01-01, 01-04)"
provides:
  - "NextAlarmCardModel.make(...): testable card state (time, label, sunrise start, pending skip, I'm Up window, One skip at a time) built only from nextAlarmSummary"
  - "NextAlarmCard: the card on Alarms Home with Skip Next, Undo and I'm Up (Turn Off Alarm), inside a 30 second TimelineView"
  - "EmptyAlarmsView: bird SF Symbol (interim mascot), No alarms yet, Tap + to set your first alarm."
  - "Row skip actions on Home: leading swipe and context menu with Skip Next, Skip (one-time) or Undo Skip"
  - "SettingsView (gear on Home) with Ring Alarms on This Device and Diagnostics > AlarmKit Lab; applyRingSetting(_:services:)"
  - "SunriseSection and AudioSection in the alarm editor with the Bedside Mode footer"
  - "AppServices.labRegistry, AppServices.engine, AppServices.makeAlarmKitLab(); scheduler.orphanExclusions wired from the same registry and defaults"
affects: [01-14, 01-16]

estimate:
  tokens: 60000
  raw_tokens: 60000
  tasks: 3
  confidence: low
actuals:
  tokens: 10483
  tasks: 3
  commits: 3
plan_head_before: 5104c00c34faf7d6c6447fadc9cd09f7eb7140ef
plan_head_after: a9bfd0c7ecc56f476db3e83495c91cbe4cafb3cf

tech-stack:
  added: []
  patterns:
    - "A view's logic lives in a value-type model built from the BirdiCore summary (NextAlarmCardModel), so the card's rules are tested without rendering"
    - "The Settings toggle and its tests call one function (applyRingSetting), so the tested path is the screen's path"
    - "The AlarmKit Lab is built on demand by AppServices.makeAlarmKitLab() from the same engine, registry, catalog and scheduler count the app uses"
    - "Editor sections take a Binding<AlarmDraft>, so Sunrise and Audio edits stay in the draft until Save"

key-files:
  created:
    - Birdi/Views/Home/NextAlarmCardModel.swift
    - Birdi/Views/Home/NextAlarmCard.swift
    - Birdi/Views/Home/EmptyAlarmsView.swift
    - Birdi/Views/Settings/SettingsView.swift
    - Birdi/Views/Editor/SunriseAudioSections.swift
    - BirdiTests/NextAlarmCardModelTests.swift
    - BirdiTests/SettingsFlowTests.swift
  modified:
    - Birdi/App/AppServices.swift
    - Birdi/Views/Home/AlarmsHomeView.swift
    - Birdi/Views/Editor/AlarmEditorView.swift

key-decisions:
  - "AppServices keeps the engine it was built with and exposes makeAlarmKitLab(), because AlarmScheduler.engine is private and the plan's services.scheduler.engine would not compile"
  - "The Settings toggle writes the stored value at once and then runs applyRingSetting in a Task, so the switch never snaps back while the resync runs; applyRingSetting always resyncs, even if the value is already set"
  - "Skip Next on the card keeps its name for one-time alarms; only the row actions say Skip for a one-time alarm, as the plan lists them"
  - "The Bedside Mode statement sits under the Audio section in full (sunrise and the pre-alarm sound, alarm tone rings either way), and Sunrise carries a one-line version, so the note is visible at the setting it affects"
  - "The card judges time with the scheduler's own clock and calendar, so a tap is checked against the same instant the library will use"

patterns-established:
  - "Home order: banner pinned on top, then Next Alarm card as its own list section, then alarm rows"
  - "Settings test rig: AppServices.make with FakeAlarmEngine, a fixed Monday 12:00 New York clock and throwaway defaults"

requirements-completed: [HOME-02, HOME-03, ACT-01, ACT-02, EDIT-02, SET-01]

coverage:
  - id: D1
    description: "Next Alarm card state: next ring as weekday and time, label (default Alarm), sunrise start only when sunrise is on, soonest ring across all alarms, nothing when no alarm is enabled"
    requirement: HOME-02
    verification:
      - kind: unit
        ref: "BirdiTests/NextAlarmCardModelTests.swift#testTracerCardShowsTheNextRingTheLabelAndTheSunriseStart, #testTheCardShowsTheSoonestRingAcrossAllAlarms, #testNoEnabledAlarmsGivesNoCard (macOS CI run 50356320333)"
        status: pass
    human_judgment: false
  - id: D2
    description: "After Skip Next the card shows Skipped <weekday> <time> with the following ring and the One skip at a time hint; Undo restores it; the skip line goes away once its time passes"
    requirement: ACT-01
    verification:
      - kind: unit
        ref: "NextAlarmCardModelTests.swift#testAfterSkipNextTheCardShowsTheSkipAndTheFollowingRingWithOneSkipAtATime, #testFlowSkipNextThenUndoRestoresTheOccurrenceOnTheCard, #testTheSkipLineGoesAwayOnceItsTimeHasPassed (run 50356320333)"
        status: pass
    human_judgment: false
  - id: D3
    description: "I'm Up is offered exactly from the window start (sunrise duration, or 30 minutes with sunrise off) until the alarm fires, tapping it moves the card to the next ring, and a stale tap outside the window changes nothing"
    requirement: ACT-02
    verification:
      - kind: unit
        ref: "NextAlarmCardModelTests.swift#testImUpAppearsWhenTheSunriseWindowOpensAndNotBefore, #testWithoutSunriseThereIsNoSunriseLineAndTheWindowIsThirtyMinutes, #testFlowImUpInsideTheWindowMovesTheCardToTheNextRing, #testFlowACardTapOutsideTheWindowIsRefusedByTheLibrary (run 50356320333)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Ring Alarms on This Device off cancels every fake alarm and keeps the rows, on reschedules them, rapid toggles end on the last value, iPhone defaults on and iPad off, and the choice survives a relaunch"
    requirement: SET-01
    verification:
      - kind: unit
        ref: "BirdiTests/SettingsFlowTests.swift (8 tests, run 50356320333)"
        status: pass
    human_judgment: false
  - id: D5
    description: "The AlarmKit Lab and the scheduler share one registry on one set of defaults: a resync, switching ringing off and on again all leave lab alarms alone, and lab alarms never enter the occurrence store"
    requirement: SET-01
    verification:
      - kind: unit
        ref: "SettingsFlowTests.swift#testTheLabAndTheSchedulerShareOneRegistrySoAResyncKeepsLabAlarms, #testTheLabCountsOnlyRealAlarmsForItsLimitReport (run 50356320333)"
        status: pass
    human_judgment: false
  - id: D6
    description: "The card, empty state, row swipe and context menu, Settings screen and Diagnostics link to the AlarmKit Lab look right and respond to touch on a device; the I'm Up button appears on its own when the window opens"
    requirement: HOME-02
    verification: []
    human_judgment: true
    rationale: "CI compiled every view and ran the logic behind them, but no test renders or taps a SwiftUI view. Layout, the 30 second TimelineView tick, swipe and menu behaviour and the sheet presentation need a look on the TestFlight build (plan 01-16)."
  - id: D7
    description: "The editor shows the Sunrise and Audio sections, the tone picker lists the 4 bundled tones, the Bedside Mode note is readable, and Cancel discards Sunrise and Audio edits"
    requirement: EDIT-02
    verification: []
    human_judgment: true
    rationale: "The sections are plain bindings into the existing draft and compiled in CI, but no test drives the editor. The plan's own human-check asks for a device look."
  - id: D8
    description: "The empty state shows the bird symbol, No alarms yet and Tap + to set your first alarm. with the + button still working"
    requirement: HOME-03
    verification: []
    human_judgment: true
    rationale: "A visual and layout deliverable with no test that renders it; the bird is an interim SF Symbol until Phase 6 art."

duration: about 20 min wall clock (two macOS CI runs of about 8 and 10 min)
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 13: Next Alarm Card, Settings and Editor Sections Summary

**A Next Alarm card on Alarms Home with Skip Next, Undo and a window-timed I'm Up button, row-level Skip and Undo Skip, an empty state, a Settings screen with the per-device ring toggle and the AlarmKit Lab entry, and Sunrise and Audio sections in the editor with the Bedside Mode note, with 20 new app tests green in macOS CI.**

## Performance

- **Duration:** about 20 min wall clock (about 17:53 to 18:13 UTC), mostly two macOS CI waits
- **Tasks:** 3 (1 tracer, 1 TDD, 1 auto)
- **Files:** 7 created, 3 modified (all within the plan's list)
- **CI:** tracer green on run 50354342810 (first attempt); all three tasks green on run 50356320333 (first attempt): app tests 122 (20 new), BirdiCore and BirdiShared unchanged
- **Local:** `bash scripts/check_guards.sh` printed `guards OK`. Nothing app-side was built or run locally (Linux, no Xcode).

## Accomplishments

- **`NextAlarmCardModel.make`** builds the card from `nextAlarmSummary` only. It returns nil when no alarm is enabled. Text is formatted with the injected calendar and locale: `timeText` is the short weekday plus short time ("Tue 7:00 AM"), `sunriseText` is "Sunrise starts 6:40 AM" only when sunrise is on, `skippedText` is "Skipped Tue 7:00 AM", `showsImUp` mirrors `isImUpAvailable`, and `skipHint` is "One skip at a time" whenever the upcoming alarm already holds a pending skip.
- **`NextAlarmCard`** sits in `TimelineView(.periodic(from: .now, by: 30))`, so I'm Up appears when its window opens and the card moves on after a ring without a touch. It shows Next alarm, the time, the label and the sunrise line. Skip Next is disabled with the hint caption when it cannot apply, a pending skip shows its text with an Undo button, and "I'm Up (Turn Off Alarm)" is a prominent button only inside the window. Every button calls `library.skipNext`, `library.undoSkip` or `library.imUp`; the card has no rule of its own.
- **Alarms Home** shows the card as its own list section above the rows, the empty state instead of the list when there are no alarms, a gear button in the leading toolbar slot that opens Settings in a sheet, and on each row a leading swipe and a context menu: Skip Next (Skip for a one-time alarm, which turns it off), Undo Skip while a skip is pending, nothing when the alarm is off.
- **`EmptyAlarmsView`** is the `bird` SF Symbol at 72 pt in secondary color at 60 percent opacity, "No alarms yet" and "Tap + to set your first alarm." (the interim mascot, layout ready for the Phase 6 art).
- **`SettingsView`** has a This Device section with the Ring Alarms on This Device toggle and the footer from the plan, and a Diagnostics section whose AlarmKit Lab row opens `AlarmKitLabView`. `applyRingSetting(_:services:)` writes the value and runs `resyncAll(reason: .settingsChange)`; the toggle and the tests both use it. This closes the 01-12 gap: the schedule banner's "turn on Ring Alarms on This Device in Settings" now points at a real screen.
- **Lab wiring (01-15 handoff).** `AppServices.make` creates `LabRegistry(defaults:)` on the same `defaults` the scheduler's occurrence store uses and sets `scheduler.orphanExclusions = { labRegistry.ids }` before anything resyncs. `makeAlarmKitLab()` builds `AlarmKitLab` on the same engine, registry and catalog, with `realScheduledCount` reading `scheduler.scheduledEntries().count`. In the live app the defaults are `.standard`.
- **Editor sections.** `SunriseSection` (Sunrise toggle; when on, Duration over `SunriseConfig.durationOptions` as "10 min" to "30 min", and Screen sunrise) and `AudioSection` (Pre-alarm sound with None plus the six `PreAlarmLoop` ids, Alarm tone over `catalog.tones`, and a 0 to 100 percent volume slider in steps of 5) edit the editor's `@State` draft, so Cancel discards them and a half-edited alarm never reaches the scheduler. The Audio footer reads: "Sunrise and the pre-alarm sound play only in Bedside Mode, which arrives in a later update. Your alarm tone rings either way."
- **Recorder.** `recorder.install(on: scheduler, library: library)` was already in `AppServices.make` from plan 01-12 and the recorder is already a stored property, so the plan's recorder wiring needed no change (see Deviations).

## Task Commits

1. **Task 1 (tracer): Next Alarm card drives Skip Next, Undo and I'm Up end to end**
   - `c922c18` feat (card model, card view, Home section, AppServices lab wiring, 12 model and flow tests)
2. **Task 2 (TDD): empty state, row skip actions, Settings ring toggle**
   - `1772ba6` feat (EmptyAlarmsView, SettingsView, Home restructure with swipe and context menu, 8 SettingsFlowTests)
3. **Task 3: editor Sunrise and Audio sections**
   - `a9bfd0c` feat (SunriseAudioSections, editor wiring)

**Plan metadata:** the `docs(01-13)` commit that follows this file.

## Decisions Made

- **`AppServices.engine` and `makeAlarmKitLab()`.** The plan builds the lab from `services.scheduler.engine`, but that property is `private` in `AlarmScheduler`. Making it internal would widen the scheduler's surface; keeping the engine on the composition root, which built it, is the smaller change and keeps the lab construction in one place.
- **The toggle writes first, then resyncs.** The binding's setter stores the new value synchronously and then starts `applyRingSetting`, so the switch reflects the tap in the same frame. `applyRingSetting` resyncs unconditionally, because `AlarmScheduler.setRingAlarmsOnThisDevice` skips the resync when the value is already set, which would have meant no resync at all after the binding's own write.
- **Rapid toggling** is safe because `resyncAll` runs one pass at a time and each pass reads the setting when the pass starts. Tests cover off-on-off (ends with nothing scheduled) and on-off-on (ends with all 10).
- **Where the Bedside Mode note goes.** The full DEC-03 sentence is the Audio footer; the Sunrise section gets a one-line version. The plan asked for one footer; two short ones put the statement next to each setting it affects.
- **One clock for the card and the actions.** The card reads `services.scheduler.now()` and `calendar()`, not the timeline's date, so an I'm Up tap is judged by the library at the same instant the card judged it.

## Deviations from Plan

### Auto-fixed Issues

None needed fixing: both CI runs were green on the first attempt.

### Other departures from the plan text

- **[Rule 3 - Blocking] `services.scheduler.engine` does not exist.** The plan's Settings snippet builds `AlarmKitLab(engine: services.scheduler.engine, ...)`, and the scheduler's engine is private. Added `AppServices.engine` and `AppServices.makeAlarmKitLab()` instead. Files: `AppServices.swift`, `SettingsView.swift`. Commit `c922c18`.
- **The recorder wiring in Task 1 was already done.** The plan says to add `recorder` to `AppServices` and call `install(on:library:)`. Plan 01-12 did both (`AppServices.recorder`, installed in `make` before any resync, with `AppServicesTests` covering it). Only the lab registry and `orphanExclusions` were new. The `install(on:` acceptance grep passes on the existing line.
- **[Rule 2 - Missing critical functionality] A lab alarm survives ring-off and on.** The plan only asks for `orphanExclusions` on launch resyncs. Because `cancelAllForRingOff` also honours the exclusions, a test (`testTheLabAndTheSchedulerShareOneRegistrySoAResyncKeepsLabAlarms`) now checks that a lab alarm survives a launch resync, ring off, and ring on. No code change was needed, only the test.
- **`NextAlarmCardModel` extras.** The type has `oneSkipHint` and `nothingUpcomingText` constants and formatting helpers `dayAndTime` and `timeOnly`. `nothingUpcomingText` ("No upcoming alarm") is shown only if every remaining occurrence is skipped, which a repeating alarm cannot reach inside the 14 day window; it keeps the type total instead of crashing.
- **The old Home overlay `ContentUnavailableView("No Alarms")` from plan 01-12 is replaced** by `EmptyAlarmsView`, as HOME-03 specifies, and the list is no longer rendered at all when empty.
- **More tests than the plan lists.** `NextAlarmCardModelTests` has 12 (the plan names 5 behaviours plus one flow): added the boundary at exactly 06:40, the card moving on after the ring, the skip line clearing after its time, soonest-across-alarms with a blank label, a dismissed-early occurrence, an I'm Up flow, and a stale-tap flow. `SettingsFlowTests` has 8: the plan's three plus on-off-on, a pass-count check, an iPad relaunch check and two lab wiring tests.
- **Tasks 2 and 3 were verified in one CI run** (50356320333) on the final code, not one run per task; the tracer had its own run. No task failed.

**Total deviations:** 0 auto-fixed bugs, 1 blocking (private `engine`), 1 missing-critical test addition, plus the departures above.
**Impact:** none on plan 01-14 or 01-16. The interface in the plan holds, and `AppServices` only grew by `engine`, `labRegistry` and `makeAlarmKitLab()`.

## Authentication Gates

None.

## Issues Encountered

None. `scripts/ci-verify.sh` ran in snapshot mode only (nothing pushed to `main`) and `git ls-remote origin 'refs/heads/ci/*'` is empty afterwards. `tmp-images/` and `.planning/state.json` were not touched, and no app icon or mascot art changed.

## Known Stubs

- **Interim mascot:** `Birdi/Views/Home/EmptyAlarmsView.swift` shows the `bird` SF Symbol where the Phase 6 mascot art goes. This is what the plan specifies (HOME-03 flagged assumption) and the layout does not change when the image is swapped.
- **Pre-alarm sound loops:** the Audio section lists the six `PreAlarmLoop` ids but no loop audio file exists until Phase 2, and nothing plays them until Bedside Mode. The footer says so. The choice is stored in the alarm.
- **Sunrise settings:** stored and read by the scheduler for the I'm Up window and the card's sunrise start, but no sunrise plays until Bedside Mode, as DEC-03 states in the footer.

## Threat Flags

None. T-01-25 is mitigated: every card and row action calls the tested library method, `imUp` re-checks the window itself (a stale tap outside it is a tested no-op), `skipNext` allows one pending skip with Undo, and turning ringing off keeps every alarm row (tested). T-01-SC: no package installs. No new network, auth or file-access surface; the lab's `Library/Sounds` writes noted in plan 01-15 now have an entry point (Settings, Diagnostics) and are unchanged.

## Not Verified

- **No SwiftUI view in this plan has been rendered or tapped.** CI compiled them and ran the logic behind them. Unchecked by anything: the card layout and wrapping at large Dynamic Type, the 30 second `TimelineView` actually making I'm Up appear when the window opens, whether the leading swipe and context menu show the right choice for each alarm state, whether the Settings sheet and the editor sheet coexist on Home (two `.sheet` modifiers on one view), whether the Toggle in Settings stays steady while the resync runs, and how the footers read.
- **The card's list section** (`listRowBackground(Color.clear)` plus custom insets) is a layout guess that needs a look on a device.
- **The time text depends on the device's locale.** The tests fix en_US and fold the narrow no-break space ICU puts before AM or PM; other locales were not exercised.
- **Nothing touched real AlarmKit.** I'm Up and Skip Next were tested through the fake engine only. The AlarmKit Lab now has an entry point, but opening it, its Copy report button and every lab measurement belong to plan 01-16.
- **Editor Cancel discarding Sunrise and Audio edits** holds because the sections write only into the `@State` draft; no test drives the editor, so it is by construction, not by a test.
- **Dismissal and replay paths** (the recorder and `handledOccurrences` with real AlarmKit event timing) are not exercised here, as in plans 01-11 and 01-12.
- Nothing app-side was built or run locally (Linux, no Xcode).

## Edge cases worth knowing (not covered by the plan)

- A one-time alarm with Skip Next turns itself off, so it leaves the card and the row shows no skip action afterwards. The row says "Skip" for it; the card button always says "Skip Next".
- Skip Next on the card acts on the soonest alarm only. A second alarm with its own pending skip still shows Undo through the card's skip line (the earliest pending skip) and through its own row.
- If two alarms ring at the same minute, the card shows the one whose ID sorts first, matching `nextAlarmSummary`; the row actions still reach either alarm.
- Saving an edit in the editor clears a pending skip (D-02), so the card's skip line disappears after an edit.
- The row skip choice is computed when the row is drawn, not on a timer, so a skip that expires while Home is open can still show Undo Skip until something redraws the list. The card, on its 30 second tick, is correct.

## User Setup Required

None.

## Next Phase Readiness

- **Plan 01-14** can add the Wake-Up Check section to `AlarmEditorView` after `AudioSection`; the sections are plain `Section` views over the same `$draft`, so the new one slots in the same way. `scheduler.includeWakeUpChecks` is untouched.
- **Plan 01-16's device session** should cover the items under Not Verified, plus the Diagnostics row: Settings (gear on Home), Diagnostics, AlarmKit Lab.
- FND-07 still waits on real measurements; the lab is now reachable.

## Self-Check: PASSED

- All seven created files and three modified files exist; commits `c922c18`, `1772ba6` and `a9bfd0c` are ancestors of HEAD; `git rev-list --count 5104c00..HEAD` gave 3 before this file.
- Acceptance greps: `I'm Up (Turn Off Alarm)` in the card 1, `One skip at a time` in the model 1, `install(on:` in AppServices 1, `Skipped Tue 7:00 AM` in the tests 2, `No alarms yet` 1, `Ring Alarms on This Device` in SettingsView 2, `swipeActions` in Home 1, `applyRingSetting` in SettingsFlowTests 13, `Bedside Mode` in the sections file 3, `durationOptions` 1, `catalog.tones` 2; key links `library.(skipNext|undoSkip|imUp)` 3, `settingsChange` in SettingsView 1.
- Plan verification: `bash scripts/ci-verify.sh ci-macos.yml` ended `ci-verify: ci-macos.yml success run 50356320333` on the final code (122 app tests, 0 failures), and `bash scripts/check_guards.sh` prints `guards OK`.

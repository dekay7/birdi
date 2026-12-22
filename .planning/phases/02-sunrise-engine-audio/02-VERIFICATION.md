---
phase: 02-sunrise-engine-audio
verified: 2026-12-22T19:16:46Z
status: human_needed
score: 75/78 must-haves verified
covered_files: [".planning/phases/02-sunrise-engine-audio/02-01-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-01-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-02-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-02-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-03-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-03-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-04-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-04-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-05-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-05-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-06-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-06-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-07-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-07-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-08-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-08-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-09-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-09-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-10-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-10-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-11-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-11-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-12-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-12-SUMMARY.md", "Birdi/App/AppServices.swift", "Birdi/App/BirdiApp.swift", "Birdi/Resources/Sounds/forest_stream.m4a", "Birdi/Resources/Sounds/gentle_birds.m4a", "Birdi/Resources/Sounds/morning_forest.m4a", "Birdi/Resources/Sounds/ocean_waves.m4a", "Birdi/Resources/Sounds/soft_rain.m4a", "Birdi/Resources/Sounds/sounds.json", "Birdi/Services/AlarmEngine.swift", "Birdi/Services/AlarmKitEngine.swift", "Birdi/Services/AlarmScheduler.swift", "Birdi/Services/AudioEngine.swift", "Birdi/Services/BatteryMonitor.swift", "Birdi/Services/BedsideCoordinator.swift", "Birdi/Services/BedsideSession.swift", "Birdi/Services/CallObserver.swift", "Birdi/Services/ScreenControlling.swift", "Birdi/Services/SunriseEngine.swift", "Birdi/Services/WakeUpPromptCoordinator.swift", "Birdi/Views/Bedside/ActiveAlarmView.swift", "Birdi/Views/Bedside/BedsideCover.swift", "Birdi/Views/Bedside/BedsideView.swift", "Birdi/Views/Bedside/SlideToWake.swift", "Birdi/Views/Diagnostics/PreviewsAndTestsView.swift", "Birdi/Views/Editor/SunriseAudioSections.swift", "Birdi/Views/Home/AlarmsHomeView.swift", "Birdi/Views/Home/BedsideNoticeView.swift", "Birdi/Views/Home/NextAlarmCard.swift", "Birdi/Views/Home/NextAlarmCardModel.swift", "Birdi/Views/Settings/AcknowledgementsView.swift", "Birdi/Views/Settings/BedsideSettingsSection.swift", "Birdi/Views/Settings/SettingsView.swift", "BirdiTests/AcknowledgementsTests.swift", "BirdiTests/AlarmKitLabTests.swift", "BirdiTests/AppBundleTests.swift", "BirdiTests/AppServicesTests.swift", "BirdiTests/AudioEngineTests.swift", "BirdiTests/BedsideCoordinatorTests.swift", "BirdiTests/BedsideEntryFlowTests.swift", "BirdiTests/BedsideSessionTests.swift", "BirdiTests/NextAlarmCardModelTests.swift", "BirdiTests/SettingsFlowTests.swift", "BirdiTests/SunriseEngineTests.swift", "BirdiTests/WakeUpPromptCoordinatorTests.swift", "Packages/BirdiCore/Sources/BirdiCore/ActiveAlarm.swift", "Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift", "Packages/BirdiCore/Sources/BirdiCore/AudioLevel.swift", "Packages/BirdiCore/Sources/BirdiCore/BedsideEntry.swift", "Packages/BirdiCore/Sources/BirdiCore/BedsideText.swift", "Packages/BirdiCore/Sources/BirdiCore/ClockDrift.swift", "Packages/BirdiCore/Sources/BirdiCore/RingTracker.swift", "Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift", "Packages/BirdiCore/Sources/BirdiCore/SoundCredits.swift", "Packages/BirdiCore/Sources/BirdiCore/SunriseCurve.swift", "Packages/BirdiCore/Sources/BirdiCore/WakeWindow.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/ActiveAlarmTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/AudioLevelTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideEntryTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideTextTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/ClockDriftTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/RingTrackerTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCreditsTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SunriseCurveTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/WakeWindowTests.swift", "Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift", "Packages/BirdiShared/Tests/BirdiSharedTests/ServiceStubTests.swift", "project.yml", "scripts/check_guards.sh", "scripts/check_sounds.py", "scripts/generate_tones.py", "scripts/make_sounds.py", "scripts/test_check_sounds.py", "scripts/test_generate_tones.py", "scripts/test_make_sounds.py"]
covered_digest: "v4:sha256:943909c4804e9d0bb9a9b4e6b6f92dd42749ed149c983b5833bc74345703d645"
behavior_unverified: 3
overrides_applied: 0
re_verification:
  previous_status: gaps_found
  previous_score: 58/66
  gaps_closed:
    - "Every exit path restores the saved brightness, also when the app goes to the background (kept until a restore is confirmed, D-23)"
    - "Dismissing the alarm restores the pre-Bedside brightness after a phone call suspended Bedside Mode"
  gaps_remaining: []
  regressions: []
behavior_unverified_items:
  - truth: "When an alarm fires while Birdi is open, the user sees the Active Alarm view and dismissing it restores the brightness (roadmap SC3). The restore is tested; presentation over an open sheet is not."
    test: "Open the alarm editor, then Settings, and let an alarm ring while each sheet is up."
    expected: "The Active Alarm view with Slide to Wake appears over the sheet, or as soon as the ring starts."
    why_human: "The root fullScreenCover sits above sheets that a child view presents. SwiftUI may refuse or delay it. No test covers presentation."
  - truth: "When a Birdi alarm starts ringing while Birdi is open, the full-screen Active Alarm view appears (02-08, ACT-04)"
    test: "Same check as the item above."
    expected: "Same as above."
    why_human: "Route tests run on the coordinator and never present the view."
  - truth: "VoiceOver users get the named action Exit Bedside Mode (02-01)"
    test: "With VoiceOver on, start Bedside Mode, wait until more than 30 seconds into the sunrise, then look for the clock and its actions."
    expected: "Exit Bedside Mode and Show I'm Up are still reachable."
    why_human: "The actions hang on the clock Text, whose opacity reaches 0. SwiftUI may drop it from the accessibility tree. No test renders the view."
coincidental_reliance_items:
  - truth: "When Bedside Mode ends off the foreground, the brightness is back at the latest when Birdi is next opened (02-11)"
    reason: incidental-ordering
    harden: "Recovery at .active assumes the window scene is already foregroundActive when SwiftUI reports .active. Nothing in the code enforces that. Confirm on a device, or also recover on UIScene.didActivateNotification."
  - truth: "A call that takes Birdi to the background does not end Bedside Mode (02-12)"
    reason: incidental-ordering
    harden: "Assumes CXCallObserver lists the call before the scene reaches .background. FakeCalls sets this up in tests; confirm on a device."
human_verification:
  - test: "(02-01) Not blocking, done by the user on a build the user chooses to deploy: tap Start Bedside Mode, see black with a dim red clock, swipe up, see the old brightness back and the phone auto-locks again after the usual delay."
    expected: "Black screen, dim red clock, old brightness and auto-lock back after swipe up."
    why_human: "UIKitScreen runs only on a phone."
  - test: "(02-01) Not blocking, done by the user on a deployed build: in Bedside Mode pull down Control Center and close it (Bedside stays), then go Home (brightness comes back)."
    expected: "Bedside Mode survives Control Center. Under D-23 the brightness comes back at once or at the next open."
    why_human: "Real scene phases and brightness writes."
  - test: "(02-04) Not blocking, on a deployed build: tap the Bedside screen, the clock brightens with the alarm time and Swipe up to exit for about 5 seconds, then fades back."
    expected: "Peek shows for about 5 seconds and fades."
    why_human: "Visual."
  - test: "(02-04) Not blocking, on a deployed build: start Bedside Mode on an alarm a few minutes away with sunrise on; once inside the window a tap shows I'm Up (Turn Off Alarm); tapping it leaves Bedside Mode and the alarm does not ring."
    expected: "The alarm does not ring."
    why_human: "AlarmKit behavior on a device."
  - test: "(02-05) Not blocking, on a deployed build: start Bedside Mode on an alarm 2 minutes away, let it ring, tap Stop on AlarmKit's banner; Bedside Mode closes and the brightness comes back."
    expected: "Bedside Mode closes and the old brightness is back."
    why_human: "AlarmKit banner and scene state on a device."
  - test: "(02-06) Not blocking: `ffplay -nodisp -loop 0 Birdi/Resources/Sounds/gentle_birds.m4a` for two passes, no click at the seam."
    expected: "No click at the seam."
    why_human: "Listening."
  - test: "(02-06) Not blocking, on a deployed build: set an alarm with each replaced tone one minute out and let it ring; the tone plays (not the system default) and loops until stopped."
    expected: "The chosen tone plays and loops. No tone was replaced; both were kept."
    why_human: "AlarmKit tone playback."
  - test: "(02-06) Not blocking: play each loop with `ffplay -nodisp -loop 0` for two passes and confirm no click at the seam."
    expected: "No click. 02-SOUNDS.md also flags morning_forest for hiss (29.7 dB of gain)."
    why_human: "Listening."
  - test: "(02-07) Not blocking, on a deployed build: a 10 minute sunrise alarm, Bedside Mode on, the screen goes from black through deep orange to soft white at full brightness right as the alarm rings."
    expected: "Full brightness at the ring."
    why_human: "Visual and timing on a device."
  - test: "(02-08) Not blocking, on a deployed build: Bedside Mode on an alarm 2 minutes out; at the ring the Active Alarm view appears over the sunrise with AlarmKit's banner; Slide to Wake stops the ring and the old brightness returns."
    expected: "View appears, slide stops the ring, brightness returns."
    why_human: "Presentation and AlarmKit on a device."
  - test: "(02-08) Not blocking, on a deployed build: with Birdi open and no Bedside Mode, let an alarm ring; the Active Alarm view appears; tap Stop on AlarmKit's banner and the view closes."
    expected: "The view closes."
    why_human: "Presentation and AlarmKit on a device."
  - test: "(02-08) Not blocking, on a deployed build: Settings, Diagnostics, Previews and tests, Show the Active Alarm screen; with VoiceOver on, double tap Slide to Wake closes it."
    expected: "Double tap closes it."
    why_human: "VoiceOver."
  - test: "(02-09) Not blocking, on a deployed build: Bedside Mode on a 10 minute sunrise alarm with Gentle birds; the sound rises from silence with the light, goes quiet in about a second as the alarm tone starts. Note whether iOS showed a microphone prompt or an orange dot; if it did, tell Claude so the user-approved fallback (.playback plus a Bluetooth warning) can be planned."
    expected: "Smooth fade in, fade out at the ring."
    why_human: "Audio on hardware."
  - test: "(02-09) Not blocking, on a deployed build: with Bluetooth earbuds connected but in their case, the pre-alarm sound plays from the phone speaker; call the phone during the window, the sound pauses, hang up before the alarm time and it comes back softly."
    expected: "Speaker output; pause and resume around the call."
    why_human: "Audio routing and interruptions."
  - test: "(02-10) Not blocking, on a deployed build with Low Power Mode off: leave Bedside Mode running unplugged near 15 percent; it closes on its own and Home shows the paused notice until Dismiss Notice."
    expected: "Automatic exit with the notice."
    why_human: "Battery events."
  - test: "(02-10) Not blocking, on a deployed build: unplugged, tap Start Bedside Mode and see the warning with Start Bedside Mode and Don't Start; with the volume all the way down see Volume is very low."
    expected: "Both warnings appear."
    why_human: "Device battery and volume."
  - test: "(02-11) Not blocking, on a TestFlight build: start Bedside Mode, then swipe home. Note whether the old brightness comes back at once. If not, open Birdi and check that it comes back then. Tell Claude which of the two happened: it shows whether iOS accepts a brightness write from the background."
    expected: "The old brightness is back at once or at the next open."
    why_human: "Only a device shows whether iOS accepts a background write."
  - test: "(02-12) Not blocking, on a TestFlight build, well before the sunrise window: with Bedside Mode on, have someone call you. Answer from the banner and minimize the call. The Bedside clock stays and the call goes on. Hang up, swipe up, and the old brightness is back."
    expected: "Bedside Mode stays on through the call."
    why_human: "SystemCallObserver runs only on a phone."
  - test: "(02-12) Not blocking, on the same build: set incoming calls to Full Screen in the iPhone's Phone settings and repeat. Answer on the full-screen call view, minimize it and go back to Birdi. Bedside Mode is still on. Note whether the call screen was bright enough to use, and whether a pre-alarm sound ever played over a call."
    expected: "Bedside Mode is still on and no sound plays over the call."
    why_human: "Depends on when iOS lists the call and whether it refuses playback."
  - test: "Open the alarm editor, then Settings, and let an alarm ring while each sheet is up."
    expected: "The Active Alarm view appears."
    why_human: "Sheet and cover presentation."
  - test: "With VoiceOver on, start Bedside Mode and wait more than 30 seconds into the sunrise."
    expected: "Exit Bedside Mode and Show I'm Up are still reachable."
    why_human: "Accessibility tree of a transparent view."
  - test: "Ring in Bedside Mode and stop the alarm from the Lock Screen."
    expected: "After unlock, Birdi shows no Bedside cover and the old brightness is back."
    why_human: "Depends on iOS behavior."
  - test: "Install over the Phase 1 build, keeping existing alarms, especially any with Rising Tone, Bright Birdsong or Light Wind."
    expected: "Each still rings and Bedside Mode plays a sound."
    why_human: "AlarmKit's handling of a deleted tone file is unverified (WR-05)."
  - test: "While the pre-alarm sound is playing, take or place a call, minimize it, leave Birdi, hang up before the alarm time and return."
    expected: "The sound comes back."
    why_human: "If iOS sends no interruption notice, the loop can stay silent (WR-08)."
---

# Phase 2: Sunrise Engine & Audio Verification Report

**Phase Goal:** The user can start Bedside Mode at night and wake to a screen sunrise and a gentle nature soundscape that finish exactly as the alarm rings, with the final sound library in place.
**Verified:** 2026-12-22T19:16:46Z
**Status:** human_needed
**Re-verification:** Yes, after gap closure plans 02-11 and 02-12

## Goal Achievement

Both earlier gaps are closed in the code, and tests that drop off-foreground writes, as the real screen does, pass in CI. No truth failed. What remains needs a phone: `UIKitScreen`, `SystemCallObserver`, the audio player, AlarmKit and the view presentation are not run by any test, and the summaries record no device run.

### Closed Gaps (full check)

| Gap | Status | Evidence |
|-----|--------|----------|
| Brightness lost when Bedside Mode ends off the foreground | CLOSED | `UIKitScreen` keeps the captured screen and returns false off the foreground (`ScreenControlling.swift` 49-62). `restoreScreen()` and `recoverSavedBrightness` delete the key only on a true result (`BedsideSession.swift`). `.active` with no session and app launch call `recoverIfNeeded()`. Tests for leaving Birdi, a banner stop while inactive, and a killed run passed. |
| Dim value restored after a call | CLOSED | `takeScreen()` prefers the in-memory value, then the stored one, then the reading. `testACallThenSlideToWakeRestoresTheBrightnessFromBeforeBedsideMode` passed. |

The earlier verification asked for a choice if iOS rejects background writes. D-23 records it: restore at the next open. A repeated restore can override a brightness the user changed in between; this is the accepted trade-off.

### Observable Truths: roadmap success criteria

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| SC1 | Entry, dim drifting clock, peek, swipe up, restore on exit, unplugged warning, low-battery exit | VERIFIED | Wired and tested on fakes. Device check pending. |
| SC2 | Sunrise ramp with I'm Up, loop fade-in on the speaker, call pause and resume, nothing outside Bedside Mode, editor says so | VERIFIED | SunriseCurve, SunriseEngine, AudioEngine, guard 14. Hardware not heard or seen. See WR-08. |
| SC3 | Active Alarm view with Slide to Wake; dismissing restores brightness | PRESENT_BEHAVIOR_UNVERIFIED | Restore, including after a call, is tested. Presentation while a sheet is open is not (WR-07). |
| SC4 | 5 loops and 2 tones, license check, Acknowledgements, Settings tips | VERIFIED | `check_sounds.py` OK; 5 AAC loops of 90 s, 2 CAF tones of 20 s, all CC0. The tones are generated, not recordings: the user chose to keep them (D-18). The roadmap wording "real recordings" does not fit them. |

### Observable Truths: plan must_haves

| Plan | Truths | Verified | Behavior unverified | Notes |
|------|--------|----------|---------------------|-------|
| 02-01 | 7 | 6 | 1 (VoiceOver exit) | "Clears the saved key" and "background exits" now read as amended by D-23 and D-24 |
| 02-02 | 7 | 7 | 0 | Regression check |
| 02-03 | 5 | 5 | 0 | Regression check |
| 02-04 | 6 | 6 | 0 | Regression check |
| 02-05 | 4 | 4 | 0 | Banner stop now tested on a screen that drops writes |
| 02-06 | 5 | 5 | 0 | Kept tones carry a `generated:` source, not an https URL |
| 02-07 | 7 | 7 | 0 | Ramp writes now foreground-only, as the real screen already behaved |
| 02-08 | 7 | 6 | 1 (view appears) | External stop closes the view: tested |
| 02-09 | 7 | 7 | 0 | |
| 02-10 | 7 | 7 | 0 | |
| 02-11 | 6 | 6 | 0 | Full check. The inactive test covers peek writes; tick writes share the same guard in `applyBrightness` |
| 02-12 | 6 | 6 | 0 | Full check. `calls.hasActiveCall` read at `.background`; only one Bool leaves `CallObserver.swift` |

**Score:** 75/78 truths verified (3 present, behavior-unverified; 0 failed)

The killed-run recovery truth was marked coincidental-reliance last time. Keeping the key until a confirmed restore fixes that. Two new, narrower ordering assumptions are listed in `coincidental_reliance_items` (advisory only).

### Required Artifacts

`verify.artifacts` passed for all 12 plans: 44/44 artifacts exist and are substantive. No stubs found.

### Key Link Verification

The 4 links of 02-11 and 02-12 verify with the tool and by reading:

| From | To | Via | Status |
|------|----|-----|--------|
| BedsideSession | ScreenControlling | `screen.capture()`, Bool result of `setBrightness` | WIRED |
| BedsideCoordinator | BedsideSession | `.active` with no session calls `recoverSavedBrightness` | WIRED |
| BedsideCoordinator | CallObserving | `environment.calls.hasActiveCall` | WIRED |
| BedsideSession | SystemCallObserver | `BedsideEnvironment.live()`, used by `AppServices` | WIRED |

For 02-01 to 02-10, `verify.key-links` reports "Target not referenced in source" because Swift refers to types, not file paths. A search by symbol found each connection still in place.

### Data-Flow Trace (Level 4)

| Artifact | Data | Source | Status |
|----------|------|--------|--------|
| BedsideView | `session.frame`, `clockOpacity` | stored alarm and scheduler clock, one second tick | FLOWING |
| ActiveAlarmView | label, fire date | scheduled entries and SwiftData | FLOWING |
| AcknowledgementsView | credits | bundled `sounds.json` | FLOWING |
| BedsideNoticeView | notice | coordinator, kept in UserDefaults | FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Manifest and final library rule | `python3 scripts/check_sounds.py` | `sounds.json OK: 11 sounds` | PASS |
| Repo guards | `bash scripts/check_guards.sh` | `guards OK` | PASS |
| Script tests | `python3 -m unittest discover -s scripts -p 'test_*.py'` | 97 tests OK | PASS |
| App tests | `gh run view 51143168581 --log` | 421 tests, 0 failures; the named gap and call tests passed | PASS |
| BirdiCore tests | `gh run view 51143168527 --log` | 325 tests passed | PASS |
| CI tree matches HEAD | `git diff 57f1a7a0969e HEAD -- . ':!.planning'` | empty | PASS |
| Local Swift build | no Swift toolchain | not run | SKIP |

### Probe Execution

No probes declared or present.

### Requirements Coverage

All 14 IDs appear in plan frontmatter and match the 14 that REQUIREMENTS.md maps to Phase 2. None are orphaned.

| Requirement | Source plans | Status | Evidence |
|-------------|--------------|--------|----------|
| BED-01 | 01, 04, 10, 12 | SATISFIED (device check pending) | Card button, black cover, peek, swipe up, call keeps the session |
| BED-02 | 01, 08, 11 | SATISFIED in code (device check pending) | Both gaps closed. Still unchecked and "Pending" in REQUIREMENTS.md |
| BED-03 | 10 | SATISFIED | Entry gates, below 15 percent exit, notice |
| BED-04 | 04 | SATISFIED | ClockDrift |
| SUN-01 | 07 | SATISFIED | Eased ramp and I'm Up; flat wash per D-01 |
| SUN-02 | 07 | SATISFIED | Re-applied every foreground tick |
| SUN-03 | 02, 07 | SATISFIED | NoOp light service, 12 s throttle, no HomeKit rows |
| AUD-01 | 09 | SATISFIED | Fade to max volume; guard 14 |
| AUD-02 | 09 | NEEDS HUMAN | Session and override in `AudioEngine.swift`; routing not run on hardware |
| AUD-03 | 09, 12 | SATISFIED on fakes (device check pending) | Pause, resume before the alarm, 5 s retry |
| ACT-04 | 05, 08 | NEEDS HUMAN | Ring detection and route tested; presentation over sheets not |
| SND-01 | 03, 06 | SATISFIED | 5 loops and 2 tones, all CC0 |
| SET-02 | 02 | SATISFIED | Settings Bedside Mode section |
| SET-03 | 02 | SATISFIED | Acknowledgements from the manifest |

### Code Review Findings (02-REVIEW.md)

CR-01 is fixed. `02-REVIEW-DISPOSITION.md` still lists it as open and should be updated by hand. None of the open findings leaves a must-have failed on present evidence.

| Finding | Severity here | Note |
|---------|---------------|------|
| WR-01 backgrounding removes a ringing Active Alarm with no session | WARNING | AlarmKit still offers Stop. Fix before Phase 3 puts challenges on this view |
| WR-02 sliding another alarm ends the session | WARNING | Follows D-11 as written, but the morning sunrise is then lost |
| WR-03 Active Alarm at brightness 0 | WARNING | Slide to Wake is very dim with sunrise or screen sunrise off |
| WR-04 Bedside Mode for an unscheduled alarm never ends | WARNING | Can show a sunrise for an alarm that will not ring |
| WR-05 removed sounds have no migration | WARNING | Check the upgrade on the phone |
| WR-06 VoiceOver may lose Exit and I'm Up | WARNING | Behavior-unverified |
| WR-07 cover may not present over a sheet | WARNING | Behavior-unverified |
| WR-08 (new) suspend for a call leaves sound marked as playing | WARNING | Confirmed by reading: `suspend()` does not touch `audio`. Whether the loop goes silent depends on iOS. D-24 opened this path |
| IN-01 to IN-04 | INFO | |

### Test Quality Audit

No skipped or disabled tests and no circular expected values found. The weak fake noted last time is fixed: `FakeScreen` now drops off-foreground writes. Assertions check values and multi-step behavior. `UIKitScreen` and `SystemCallObserver` have no tests.

### Anti-Patterns Found

No `TBD`, `FIXME`, `XXX`, `TODO`, `HACK` or placeholder markers in the covered files.

### Advisory (New Scope, Unevidenced)

None. No new-scope finding was rated a blocker.

### Decision Coverage

All trackable CONTEXT.md decisions are honored by shipped artifacts (24/24).

### Human Verification Required

None of these have been run. The 19 `<human-check>` blocks from the plans come first, then 5 added by verification. The `human_verification` list in the frontmatter gives each one with its expected result.

#### Basics, brightness and calls (do these first)

1. **Swipe home during Bedside Mode** (02-11). Old brightness returns at once or at the next open. Note which.
2. **Call before the sunrise window, banner** (02-12). Bedside Mode stays on.
3. **Call with full-screen call view** (02-12). Bedside Mode stays on; no sound over the call.
4. **Call during the pre-alarm sound** (02-09, WR-08). Sound pauses and comes back, also after leaving Birdi.
5. **Start and swipe up** (02-01). Brightness and auto-lock return.
6. **Control Center, then Home** (02-01).

#### Waking

7. **10 minute sunrise** (02-07). Full brightness as the alarm rings.
8. **Sound fade in and out** (02-09). Also note any microphone prompt or orange dot.
9. **Active Alarm and Slide to Wake** (02-08).
10. **Stop on AlarmKit's banner**, in Bedside Mode (02-05) and outside it (02-08).
11. **Stop from the Lock Screen.**
12. **Ring while the editor or Settings is open** (WR-07).
13. **I'm Up** (02-04).

#### Other

14. **Peek** (02-04).
15. **Low battery exit** (02-10).
16. **Unplugged and low volume warnings** (02-10).
17. **VoiceOver:** Slide to Wake (02-08), and Exit and I'm Up after the clock fades (WR-06).
18. **Loop seams and tones** (02-06, three checks).
19. **Upgrade over the Phase 1 build** (WR-05).

### Gaps Summary

No gaps block the goal in code. The phase cannot be marked passed until the device checks are done.

---

_Verified: 2026-12-22T19:16:46Z_
_Verifier: Claude (gsd-verifier)_

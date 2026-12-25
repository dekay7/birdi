---
phase: 02-sunrise-engine-audio
verified: 2026-12-25T01:42:17Z
status: human_needed
score: 92/96 must-haves verified
covered_files: [".planning/phases/02-sunrise-engine-audio/02-01-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-01-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-02-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-02-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-03-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-03-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-04-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-04-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-05-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-05-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-06-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-06-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-07-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-07-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-08-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-08-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-09-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-09-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-10-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-10-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-11-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-11-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-12-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-12-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-13-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-13-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-14-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-14-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-15-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-15-SUMMARY.md", "Birdi/App/AppServices.swift", "Birdi/App/BirdiApp.swift", "Birdi/Resources/Sounds/forest_stream.m4a", "Birdi/Resources/Sounds/gentle_birds.m4a", "Birdi/Resources/Sounds/morning_forest.m4a", "Birdi/Resources/Sounds/ocean_waves.m4a", "Birdi/Resources/Sounds/soft_rain.m4a", "Birdi/Resources/Sounds/sounds.json", "Birdi/Services/AlarmEngine.swift", "Birdi/Services/AlarmKitEngine.swift", "Birdi/Services/AlarmScheduler.swift", "Birdi/Services/AudioEngine.swift", "Birdi/Services/BatteryMonitor.swift", "Birdi/Services/BedsideCoordinator.swift", "Birdi/Services/BedsideSession.swift", "Birdi/Services/CallObserver.swift", "Birdi/Services/ScreenControlling.swift", "Birdi/Services/SunriseEngine.swift", "Birdi/Services/WakeUpPromptCoordinator.swift", "Birdi/Views/Bedside/ActiveAlarmView.swift", "Birdi/Views/Bedside/ActiveAlarmWindow.swift", "Birdi/Views/Bedside/BedsideCover.swift", "Birdi/Views/Bedside/BedsideView.swift", "Birdi/Views/Bedside/SlideToWake.swift", "Birdi/Views/Diagnostics/PreviewsAndTestsView.swift", "Birdi/Views/Editor/SunriseAudioSections.swift", "Birdi/Views/Home/AlarmsHomeView.swift", "Birdi/Views/Home/BedsideNoticeView.swift", "Birdi/Views/Home/NextAlarmCard.swift", "Birdi/Views/Home/NextAlarmCardModel.swift", "Birdi/Views/Settings/AcknowledgementsView.swift", "Birdi/Views/Settings/BedsideSettingsSection.swift", "Birdi/Views/Settings/SettingsView.swift", "BirdiTests/AcknowledgementsTests.swift", "BirdiTests/ActiveAlarmWindowTests.swift", "BirdiTests/AlarmKitLabTests.swift", "BirdiTests/AppBundleTests.swift", "BirdiTests/AppServicesTests.swift", "BirdiTests/AudioEngineTests.swift", "BirdiTests/BedsideCoordinatorTests.swift", "BirdiTests/BedsideEntryFlowTests.swift", "BirdiTests/BedsideSessionTests.swift", "BirdiTests/NextAlarmCardModelTests.swift", "BirdiTests/SettingsFlowTests.swift", "BirdiTests/SunriseEngineTests.swift", "BirdiTests/WakeUpPromptCoordinatorTests.swift", "Packages/BirdiCore/Sources/BirdiCore/ActiveAlarm.swift", "Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift", "Packages/BirdiCore/Sources/BirdiCore/AudioLevel.swift", "Packages/BirdiCore/Sources/BirdiCore/BedsideEntry.swift", "Packages/BirdiCore/Sources/BirdiCore/BedsideText.swift", "Packages/BirdiCore/Sources/BirdiCore/ClockDrift.swift", "Packages/BirdiCore/Sources/BirdiCore/RingTracker.swift", "Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift", "Packages/BirdiCore/Sources/BirdiCore/SoundCredits.swift", "Packages/BirdiCore/Sources/BirdiCore/SunriseCurve.swift", "Packages/BirdiCore/Sources/BirdiCore/WakeWindow.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/ActiveAlarmTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/AudioLevelTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideEntryTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideTextTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/ClockDriftTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/RingTrackerTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCreditsTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SunriseCurveTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/WakeWindowTests.swift", "Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift", "Packages/BirdiShared/Tests/BirdiSharedTests/ServiceStubTests.swift", "project.yml", "scripts/check_guards.sh", "scripts/check_sounds.py", "scripts/generate_tones.py", "scripts/make_sounds.py", "scripts/test_check_sounds.py", "scripts/test_generate_tones.py", "scripts/test_make_sounds.py"]
covered_digest: "v4:sha256:f8ff1c59d21b37b4d55a8a91300aa16ed77459bb6ddac7518711760e48c28f01"
behavior_unverified: 4
overrides_applied: 0
re_verification:
  previous_status: human_needed
  previous_score: 75/78
  gaps_closed:
    - "G-02-20: the Active Alarm shows above an open alarm editor and open Settings (proven with real sheets in the simulator)"
    - "Previous behavior-unverified: roadmap SC3 and 02-08 presentation over a sheet"
  gaps_remaining:
    - "G-02-2 and G-02-17: fixed in code, not confirmed on a phone"
    - "G-02-19: implemented, not confirmed on a phone"
  regressions: []
behavior_unverified_items:
  - truth: "The old brightness is back on the Home Screen after leaving Birdi in Bedside Mode, with or without a call (G-02-2, G-02-17)"
    test: "On a phone, leave Bedside Mode with a swipe home, once without and once during a call."
    expected: "The old brightness is back at once, before Birdi is opened again."
    why_human: "Birdi writes it at .inactive. Tests use a fake screen told to accept that write. Only a phone shows whether iOS does."
  - truth: "The pre-alarm sound is heard during a phone call when iOS allows it (G-02-19, AUD-03)"
    test: "Take a call and a FaceTime call during the sunrise and stay in Birdi."
    expected: "The sound is back within about 5 seconds. If iOS refuses, it returns after the call."
    why_human: "Tests use FakeAudio. SystemAudioPlayer is run by no test."
  - truth: "During a call Birdi never takes the call's audio away and never forces the speaker (02-15)"
    test: "Same calls, once held at the ear and once on speaker."
    expected: "The call stays clear on the output you chose."
    why_human: "The category options and the skipped speaker override exist in code. Their effect on a live call is iOS behavior."
  - truth: "VoiceOver users get the named action Exit Bedside Mode (02-01)"
    test: "With VoiceOver on, start Bedside Mode and wait more than 30 seconds into the sunrise."
    expected: "Exit Bedside Mode and Show I'm Up are still reachable."
    why_human: "The actions hang on the clock Text, whose opacity reaches 0. No test renders it. Skipped in UAT test 21."
coincidental_reliance_items:
  - truth: "When Bedside Mode ends off the foreground, the brightness is back at the latest when Birdi is next opened (02-11)"
    reason: incidental-ordering
    harden: "Recovery at .active assumes the window scene is already foregroundActive when SwiftUI reports .active. Nothing in the code enforces that. Confirm on a device, or also recover on UIScene.didActivateNotification."
  - truth: "A call that takes Birdi to the background does not end Bedside Mode (02-12)"
    reason: incidental-ordering
    harden: "Assumes CXCallObserver lists the call before the scene reaches .background. FakeCalls sets this up in tests; confirm on a device."
human_verification:
  - test: "(02-13) Not blocking, on a TestFlight build, with Auto-Brightness on as usual: set the brightness to about half and note the Control Center slider. Start Bedside Mode, wait 5 seconds and swipe home. Look at the brightness on the Home Screen and at the slider before you open Birdi again."
    expected: "The old brightness is back on the Home Screen at once. If it is only a little off, repeat with Auto-Brightness off (Settings, Accessibility, Display and Text Size) and say whether that changes it."
    why_human: "Only a phone shows whether iOS takes the write as Birdi leaves (G-02-2). Open."
  - test: "(02-13) Not blocking, same build: during the sunrise, with a phone or FaceTime call running, swipe home, then open Birdi again."
    expected: "The old brightness is back on the Home Screen while the call goes on. Back in Birdi, the sunrise continues at its level for that time."
    why_human: "Real call, scene phases and brightness (G-02-17). Open."
  - test: "(02-13) Not blocking, same build: in Bedside Mode open and close Control Center. Then let the alarm ring with Bedside Mode open."
    expected: "The screen brightens while Control Center is open and dims again after it. Bedside Mode stays on. At the ring the screen stays at full brightness; tell Claude if AlarmKit's banner makes it drop."
    why_human: "Whether AlarmKit's banner makes Birdi inactive is visible only on a phone. Open; run this first."
  - test: "(02-14) Not blocking, on a TestFlight build: set an alarm two minutes out. Tap + to add another alarm, type a label and leave the keyboard open until the alarm rings. Slide to Wake, then look at the editor."
    expected: "The Active Alarm view covers the editor and the keyboard is gone. After the slide the ring stops and the editor is still open with the label you typed. Save works."
    why_human: "CI has no AlarmKit banner, no real keyboard and no finger on the slider (G-02-20). Open."
  - test: "(02-14) Not blocking, same build: let an alarm ring with Settings open, once on Alarms Home with nothing open, and once in Bedside Mode. Stop one of them on AlarmKit's banner instead of sliding."
    expected: "The Active Alarm view appears each time and goes away when the alarm stops. In Bedside Mode it fades in over the sunrise, and the old brightness is back after the slide."
    why_human: "The view moved to a new window, so cases that passed before need one more look. Open."
  - test: "(02-15) Not blocking, on a TestFlight build, with a helper on another phone: Bedside Mode on, in the last 10 minutes of a sunrise with a pre-alarm sound. Have the helper call you. Answer, minimize the call and stay in Birdi for a minute, once with the phone at your ear and once on speaker. Repeat once with FaceTime."
    expected: "The sound pauses as the call comes in and is back within about 5 seconds. Tell Claude: can you hear it, does it come from the earpiece or the speaker, does the call stay clear and on the output you chose, and does the helper hear the sound? If it never comes back during the call, iOS refused, and it should return after you hang up."
    why_human: "Apple's documentation does not say what either person hears (G-02-19). Open."
  - test: "(02-15) Not blocking, same build: stay on a call in Bedside Mode until the alarm rings."
    expected: "The pre-alarm sound is gone within about a second of the ring, and Slide to Wake works. Note whether you hear the alarm during the call."
    why_human: "How AlarmKit rings during a call is only visible on a phone. Open."
  - test: "(02-15) Not blocking, same build: with the sound playing during a call, go to the Home Screen, wait 10 seconds, return to Birdi, then hang up before the alarm time. If you have Bluetooth earbuds, do it once with them connected but in their case."
    expected: "No sound on the Home Screen. It returns with Birdi, and after the call it plays from the speaker."
    why_human: "Real background, audio route and call end. Open."
  - test: "(02-08) Not blocking, on a deployed build: Settings, Diagnostics, Previews and tests, Show the Active Alarm screen; with VoiceOver on, double tap Slide to Wake closes it."
    expected: "Double tap closes it."
    why_human: "VoiceOver. Skipped in UAT test 12. Open."
  - test: "(02-10) Not blocking, on a deployed build with Low Power Mode off: leave Bedside Mode running unplugged near 15 percent; it closes on its own and Home shows the paused notice until Dismiss Notice."
    expected: "Automatic exit with the notice."
    why_human: "Battery events. Blocked in UAT test 15. Open."
  - test: "With VoiceOver on, start Bedside Mode and wait more than 30 seconds into the sunrise."
    expected: "Exit Bedside Mode and Show I'm Up are still reachable."
    why_human: "Accessibility tree of a transparent view. Skipped in UAT test 21. Open."
  - test: "(02-01) Not blocking, done by the user on a build the user chooses to deploy: tap Start Bedside Mode, see black with a dim red clock, swipe up, see the old brightness back and the phone auto-locks again after the usual delay."
    expected: "Black screen, dim red clock, old brightness and auto-lock back after swipe up."
    why_human: "UIKitScreen runs only on a phone. Passed in UAT test 1; no repeat needed."
  - test: "(02-01) Not blocking, done by the user on a deployed build: in Bedside Mode pull down Control Center and close it (Bedside stays), then go Home (brightness comes back)."
    expected: "Bedside Mode survives Control Center. Under D-23 the brightness comes back at once or at the next open."
    why_human: "Real scene phases and brightness writes. Failed in UAT test 2 (G-02-2). Superseded by the 02-13 checks."
  - test: "(02-04) Not blocking, on a deployed build: tap the Bedside screen, the clock brightens with the alarm time and Swipe up to exit for about 5 seconds, then fades back."
    expected: "Peek shows for about 5 seconds and fades."
    why_human: "Visual. Passed in UAT test 3; no repeat needed."
  - test: "(02-04) Not blocking, on a deployed build: start Bedside Mode on an alarm a few minutes away with sunrise on; once inside the window a tap shows I'm Up (Turn Off Alarm); tapping it leaves Bedside Mode and the alarm does not ring."
    expected: "The alarm does not ring."
    why_human: "AlarmKit behavior on a device. Passed in UAT test 4; no repeat needed."
  - test: "(02-05) Not blocking, on a deployed build: start Bedside Mode on an alarm 2 minutes away, let it ring, tap Stop on AlarmKit's banner; Bedside Mode closes and the brightness comes back."
    expected: "Bedside Mode closes and the old brightness is back."
    why_human: "AlarmKit banner and scene state on a device. Passed in UAT test 5; no repeat needed."
  - test: "(02-06) Not blocking: `ffplay -nodisp -loop 0 Birdi/Resources/Sounds/gentle_birds.m4a` for two passes, no click at the seam."
    expected: "No click at the seam."
    why_human: "Listening. Passed in UAT test 6; no repeat needed."
  - test: "(02-06) Not blocking, on a deployed build: set an alarm with each replaced tone one minute out and let it ring; the tone plays (not the system default) and loops until stopped."
    expected: "The chosen tone plays and loops. No tone was replaced; both were kept."
    why_human: "AlarmKit tone playback. Passed in UAT test 7; no repeat needed."
  - test: "(02-06) Not blocking: play each loop with `ffplay -nodisp -loop 0` for two passes and confirm no click at the seam."
    expected: "No click. 02-SOUNDS.md also flags morning_forest for hiss (29.7 dB of gain)."
    why_human: "Listening. Passed in UAT test 8; no repeat needed."
  - test: "(02-07) Not blocking, on a deployed build: a 10 minute sunrise alarm, Bedside Mode on, the screen goes from black through deep orange to soft white at full brightness right as the alarm rings."
    expected: "Full brightness at the ring."
    why_human: "Visual and timing on a device. Passed in UAT test 9; no repeat needed."
  - test: "(02-08) Not blocking, on a deployed build: Bedside Mode on an alarm 2 minutes out; at the ring the Active Alarm view appears over the sunrise with AlarmKit's banner; Slide to Wake stops the ring and the old brightness returns."
    expected: "View appears, slide stops the ring, brightness returns."
    why_human: "Presentation and AlarmKit on a device. Passed in UAT test 10 on the earlier build. Covered again by the second 02-14 check."
  - test: "(02-08) Not blocking, on a deployed build: with Birdi open and no Bedside Mode, let an alarm ring; the Active Alarm view appears; tap Stop on AlarmKit's banner and the view closes."
    expected: "The view closes."
    why_human: "Presentation and AlarmKit on a device. Passed in UAT test 11 on the earlier build. Covered again by the second 02-14 check."
  - test: "(02-09) Not blocking, on a deployed build: Bedside Mode on a 10 minute sunrise alarm with Gentle birds; the sound rises from silence with the light, goes quiet in about a second as the alarm tone starts. Note whether iOS showed a microphone prompt or an orange dot; if it did, tell Claude so the user-approved fallback (.playback plus a Bluetooth warning) can be planned."
    expected: "Smooth fade in, fade out at the ring."
    why_human: "Audio on hardware. Passed in UAT test 13; no repeat needed."
  - test: "(02-09) Not blocking, on a deployed build: with Bluetooth earbuds connected but in their case, the pre-alarm sound plays from the phone speaker; call the phone during the window, the sound pauses, hang up before the alarm time and it comes back softly."
    expected: "Speaker output; pause and resume around the call."
    why_human: "Audio routing and interruptions. Passed in UAT test 14. The call behavior changed with D-16; the 02-15 checks replace it."
  - test: "(02-10) Not blocking, on a deployed build: unplugged, tap Start Bedside Mode and see the warning with Start Bedside Mode and Don't Start; with the volume all the way down see Volume is very low."
    expected: "Both warnings appear."
    why_human: "Device battery and volume. Passed in UAT test 16; no repeat needed."
  - test: "(02-11) Not blocking, on a TestFlight build: start Bedside Mode, then swipe home. Note whether the old brightness comes back at once. If not, open Birdi and check that it comes back then. Tell Claude which of the two happened: it shows whether iOS accepts a brightness write from the background."
    expected: "The old brightness is back at once or at the next open."
    why_human: "Only a device shows whether iOS accepts a background write. Failed in UAT test 17 (G-02-17). Superseded by the 02-13 checks."
  - test: "(02-12) Not blocking, on a TestFlight build, well before the sunrise window: with Bedside Mode on, have someone call you. Answer from the banner and minimize the call. The Bedside clock stays and the call goes on. Hang up, swipe up, and the old brightness is back."
    expected: "Bedside Mode stays on through the call."
    why_human: "SystemCallObserver runs only on a phone. Passed in UAT test 18; no repeat needed."
  - test: "(02-12) Not blocking, on the same build: set incoming calls to Full Screen in the iPhone's Phone settings and repeat. Answer on the full-screen call view, minimize it and go back to Birdi. Bedside Mode is still on. Note whether the call screen was bright enough to use, and whether a pre-alarm sound ever played over a call."
    expected: "Bedside Mode is still on and no sound plays over the call."
    why_human: "Depends on when iOS lists the call and whether it refuses playback. Passed in UAT test 19. Its wording about no sound over the call is replaced by D-16."
---

# Phase 2: Sunrise Engine & Audio Verification Report

**Phase Goal:** The user can start Bedside Mode at night and wake to a screen sunrise and a gentle nature soundscape that finish exactly as the alarm rings, with the final sound library in place.
**Verified:** 2026-12-25T01:42:17Z
**Status:** human_needed
**Re-verification:** Yes, after gap plans 02-13, 02-14 and 02-15

## Goal Achievement

No truth failed in the code. One of the four UAT gaps (G-02-20) is closed and proven in the simulator. The other three are built and tested on fakes, but only a phone can show that they work. The phase cannot be marked passed yet.

The previous report had no `gaps:` list. The gaps checked here are the four in `02-UAT.md`, which still reads `status: failed` for each.

### UAT Gap Closure (full check)

| Gap | Result | Evidence |
|-----|--------|----------|
| G-02-20 Active Alarm missing under sheets | CLOSED | `ActiveAlarmWindow` is a `UIWindow` at `.alert + 1`, applied at `BirdiApp.swift:24` and driven by `coordinator.route`. The Bedside cover now follows `session` only. Three tests put the real editor, Settings and cover on screen and passed |
| G-02-2 brightness not fully restored on leave | DEVICE CHECK NEEDED | `.inactive` calls `lendBrightness()` (`BedsideCoordinator.swift:244`, `BedsideSession.swift:373`). The root cause was recorded as inconclusive, so this may not fix it |
| G-02-17 brightness not restored on leave during a call | DEVICE CHECK NEEDED | Same write. During a call, reopening dims again by design (D-24), so the fix rests wholly on iOS accepting the write at `.inactive` |
| G-02-19 sound during a call | DEVICE CHECK NEEDED | `.playback` with `.mixWithOthers` while a call is active, no speaker override, three-interruption limit, `hold()` on suspend |

### Observable Truths: roadmap success criteria

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| SC1 | Entry, dim drifting clock, peek, swipe up, restore on exit, unplugged warning, low-battery exit | VERIFIED | Tests pass. Swipe-up restore, peek and warnings passed on the phone (UAT 1, 3, 16). The low-battery exit was never run there (UAT 15 blocked) |
| SC2 | Sunrise ramp with I'm Up, loop fade-in on the speaker, sound during a call when iOS allows it, nothing outside Bedside Mode | VERIFIED | SunriseCurve, SunriseEngine, AudioEngine, guard 14. Ramp and fade passed on the phone (UAT 9, 13). The call part is listed separately below |
| SC3 | Active Alarm view with Slide to Wake; dismissing restores brightness | VERIFIED | Was behavior-unverified. Now proven with sheets open; restore after slide is asserted |
| SC4 | 5 loops and 2 tones, license check, Acknowledgements, Settings tips | VERIFIED | `check_sounds.py` OK, 11 manifest entries. The 2 tones are generated, not recordings: the user chose to keep them (D-18) |

SC4's words "real recordings" still do not fit the tones. To close that for good, add an override with your name, or reword the criterion.

### Observable Truths: plan must_haves

| Plan | Truths | Verified | Behavior unverified | Notes |
|------|--------|----------|---------------------|-------|
| 02-01 | 7 | 6 | 1 (VoiceOver exit) | Regression check |
| 02-02 | 7 | 7 | 0 | Regression check |
| 02-03 | 5 | 5 | 0 | Regression check |
| 02-04 | 6 | 6 | 0 | Regression check |
| 02-05 | 4 | 4 | 0 | Regression check |
| 02-06 | 5 | 5 | 0 | Regression check |
| 02-07 | 7 | 7 | 0 | Regression check |
| 02-08 | 7 | 7 | 0 | Presentation now tested. "In the same cover" is replaced by D-25 |
| 02-09 | 7 | 7 | 0 | "No mixing options" and "a call pauses the loop" now read as amended by D-16 |
| 02-10 | 7 | 7 | 0 | Regression check |
| 02-11 | 6 | 6 | 0 | VERIFIED (coincidental-reliance) for next-open recovery. "Inactive restores nothing" is replaced by the amended D-23 |
| 02-12 | 6 | 6 | 0 | VERIFIED (coincidental-reliance) for the call suspend |
| 02-13 | 5 | 5 | 0 | Full check. Each rule has a passing test on the fake screen |
| 02-14 | 5 | 5 | 0 | Full check. `ActiveAlarmWindow` touches neither AlarmKit nor audio |
| 02-15 | 6 | 5 | 1 (call audio and output) | Full check. See WR-09 and WR-10 |

The amended truths follow user decisions of 2026-12-24 recorded in `02-CONTEXT.md` (D-16, D-23, D-25). No override was needed.

### Observable Truths: UAT gap outcomes

| Truth | Status |
|-------|--------|
| Old brightness back after leaving Birdi, with or without a call (G-02-2, G-02-17) | PRESENT_BEHAVIOR_UNVERIFIED |
| Sound heard during a call when iOS allows it (G-02-19) | PRESENT_BEHAVIOR_UNVERIFIED |

**Score:** 92/96 truths verified (4 present, behavior-unverified; 0 failed)

### Required Artifacts

`verify.artifacts` passed for 14 of 15 plans. 02-15 reports one miss: `scripts/check_guards.sh` lacks the literal `setCategory`. This is a false alarm. The script writes `set[C]ategory` so it does not match itself, as the plan asked. I added `.mixWithOthers` to the `.playAndRecord` line in a scratch clone, and guard 14 failed as it should.

### Key Link Verification

The links of 02-11 to 02-15 all verify. For 02-01 to 02-10 the tool mostly reports "Target not referenced in source" because Swift refers to types, not file paths. The files involved are covered by the passing tests. Guard and symbol checks for the changed links:

| From | To | Via | Status |
|------|----|-----|--------|
| BirdiApp | ActiveAlarmWindow | `.activeAlarmWindow(services.bedside)` | WIRED |
| ActiveAlarmWindow | BedsideCoordinator | `route` shows it, `slideToWake()` ends it | WIRED |
| BedsideCoordinator | BedsideSession | `lendBrightness()`, `takeBrightnessBack()` | WIRED |
| BedsideSession | PreAlarmAudioController | `isCallActive`, `hold()` | WIRED |
| BedsideCover | BedsideCoordinator | `session`, `coverDismissed()` | WIRED |

### Data-Flow Trace (Level 4)

| Artifact | Data | Source | Status |
|----------|------|--------|--------|
| ActiveAlarmWindow | label, fire date | AlarmKit live alarms, scheduled entries, SwiftData, through `route` | FLOWING |
| BedsideView | `session.frame`, `clockOpacity` | stored alarm and scheduler clock | FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| App tests | `gh run view 51701342691 --log` | 437 tests, 0 failures; the new window, brightness and call tests passed | PASS |
| Package tests | same log | BirdiCore 325, BirdiShared 30, all passed | PASS |
| CI tree matches HEAD | `git diff 5782ad9 HEAD -- . ':!.planning'` | empty (the run was on a snapshot commit on top of 3f280f2) | PASS |
| Repo guards | `bash scripts/check_guards.sh` | `guards OK` | PASS |
| Sound manifest | `python3 scripts/check_sounds.py` | `sounds.json OK: 11 sounds` | PASS |
| Script tests | `python3 -m unittest discover -s scripts` | 97 tests OK | PASS |
| Local Swift build | no Swift toolchain | not run | SKIP |

### Probe Execution

No probes declared or present.

### Requirements Coverage

All 14 IDs appear in plan frontmatter and match the 14 that REQUIREMENTS.md maps to Phase 2. None are orphaned.

| Requirement | Source plans | Status | Evidence |
|-------------|--------------|--------|----------|
| BED-01 | 01, 04, 10, 12 | SATISFIED | Card button, black cover, peek, swipe up; passed on the phone |
| BED-02 | 01, 08, 11, 13 | NEEDS HUMAN | Restore on swipe up and dismiss works. Restore on leaving is unconfirmed. Still unchecked and "Pending" in REQUIREMENTS.md; leave it so |
| BED-03 | 10 | SATISFIED (exit not seen on a phone) | Entry gates, below 15 percent exit, notice |
| BED-04 | 04 | SATISFIED | ClockDrift |
| SUN-01 | 07 | SATISFIED | Eased ramp and I'm Up |
| SUN-02 | 07 | SATISFIED | Re-applied every foreground tick |
| SUN-03 | 02, 07 | SATISFIED | NoOp light service, throttle, no HomeKit rows |
| AUD-01 | 09, 15 | SATISFIED | Fade to max volume, hold on suspend, guard 14 |
| AUD-02 | 09, 15 | SATISFIED | Speaker routing passed on the phone (UAT 14) on the earlier build. The call exception needs the device check |
| AUD-03 | 09, 12, 15 | NEEDS HUMAN | Rules pass on FakeAudio. Nobody has heard it during a call. Checked off in REQUIREMENTS.md ahead of that proof |
| ACT-04 | 05, 08, 14 | SATISFIED (device check pending) | Ring detection, route, and the window over real sheets |
| SND-01 | 03, 06 | SATISFIED | 5 loops and 2 tones, all CC0 |
| SET-02 | 02 | SATISFIED | Settings Bedside Mode section |
| SET-03 | 02 | SATISFIED | Acknowledgements from the manifest |

### Code Review Findings (02-REVIEW.md)

WR-07 and WR-08 are fixed. None of the open findings fails a must-have in normal use.

| Finding | Severity here | Note |
|---------|---------------|------|
| WR-09 (new) two alarms ringing at once | WARNING | Confirmed by reading `handleLive`: after B ends, A has no Slide to Wake and `ringingAlarmID` is nil. Starting Bedside Mode then, inside its window, would play sound over A's tone, against D-14. Needs two overlapping rings; no test covers it |
| WR-01 backgrounding removes a ringing Active Alarm with no session | WARNING | AlarmKit still offers Stop. Fix before Phase 3 puts challenges on this view |
| WR-02 sliding another alarm ends the session | WARNING | The morning sunrise is then lost |
| WR-03 Active Alarm at brightness 0 | WARNING | Slide to Wake is very dim with sunrise off |
| WR-04 Bedside Mode for an unscheduled alarm never ends | WARNING | Can show a sunrise for an alarm that will not ring |
| WR-05 removed sounds have no migration | WARNING | The user had no alarm using them (UAT 23) |
| WR-06 VoiceOver may lose Exit and I'm Up | WARNING | Behavior-unverified |
| WR-10 (new) refused session switch leaves the player running at volume 0 | WARNING | Silent, as a pause would be, but `hold()` then skips releasing the session |
| IN-01 to IN-06 | INFO | |

### Risk to check on the phone

02-13 writes the old brightness whenever the scene turns inactive. If AlarmKit's banner makes Birdi inactive at the ring, the screen would drop from full sunrise to the night setting, under the Active Alarm view. No test can show this. The third 02-13 device check covers it, so run it first.

### Anti-Patterns Found

No `TBD`, `FIXME`, `XXX`, `TODO`, `HACK` or skipped tests in the changed files.

| File | Pattern | Severity | Impact |
|------|---------|----------|--------|
| `02-UAT.md` test 19 | `result: pass` under a new `expected:` line that the note says was not met | WARNING | The record reads as proven when it is not. Re-run the check |
| `02-CONTEXT.md` D-15 | Still names a `.playback` session | INFO | AUD-02 has the current rule |

### Advisory (New Scope, Unevidenced)

None. No new-scope finding was rated a blocker.

### Human Verification Required

The frontmatter lists every deferred check from the plans, plus one added by this report. Most older ones already passed in UAT and need no repeat; each says so. These are still open, in order:

1. **AlarmKit banner and Control Center** (02-13). The screen stays at full brightness at the ring.
2. **Swipe home with no call** (02-13, G-02-2). Old brightness is back on the Home Screen.
3. **Swipe home during a call** (02-13, G-02-17). Same, and the sunrise continues on return.
4. **Ring with the editor and keyboard open** (02-14). The view covers both; your label is still there.
5. **Ring with Settings open, on Home and in Bedside Mode** (02-14). Stop one on AlarmKit's banner.
6. **Call during the sunrise** (02-15). Can you hear the sound, where from, is the call clear, does the helper hear it?
7. **Stay on a call until the alarm rings** (02-15). Sound stops; Slide to Wake works.
8. **Leave Birdi during a call, return, hang up** (02-15).
9. **Low battery exit** (02-10). Blocked in UAT.
10. **VoiceOver:** Slide to Wake, and Exit and I'm Up after the clock fades. Skipped in UAT. If you will not test VoiceOver, accept it with an override:

```yaml
overrides:
  - must_have: "VoiceOver users get the named action Exit Bedside Mode"
    reason: "{why this is acceptable}"
    accepted_by: "{your name}"
    accepted_at: "{ISO timestamp}"
```

### Gaps Summary

No gaps block the goal in code. What remains is proof on a phone, mainly for the two brightness fixes and the sound during a call.

---

_Verified: 2026-12-25T01:42:17Z_
_Verifier: Claude (gsd-verifier)_

---
phase: 02-sunrise-engine-audio
verified: 2026-12-22T12:22:39Z
status: gaps_found
score: 58/66 must-haves verified
covered_files: [".planning/phases/02-sunrise-engine-audio/02-01-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-01-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-02-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-02-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-03-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-03-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-04-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-04-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-05-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-05-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-06-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-06-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-07-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-07-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-08-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-08-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-09-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-09-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-10-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-10-SUMMARY.md", "Birdi/App/AppServices.swift", "Birdi/App/BirdiApp.swift", "Birdi/Resources/Sounds/forest_stream.m4a", "Birdi/Resources/Sounds/gentle_birds.m4a", "Birdi/Resources/Sounds/morning_forest.m4a", "Birdi/Resources/Sounds/ocean_waves.m4a", "Birdi/Resources/Sounds/soft_rain.m4a", "Birdi/Resources/Sounds/sounds.json", "Birdi/Services/AlarmEngine.swift", "Birdi/Services/AlarmKitEngine.swift", "Birdi/Services/AlarmScheduler.swift", "Birdi/Services/AudioEngine.swift", "Birdi/Services/BatteryMonitor.swift", "Birdi/Services/BedsideCoordinator.swift", "Birdi/Services/BedsideSession.swift", "Birdi/Services/ScreenControlling.swift", "Birdi/Services/SunriseEngine.swift", "Birdi/Services/WakeUpPromptCoordinator.swift", "Birdi/Views/Bedside/ActiveAlarmView.swift", "Birdi/Views/Bedside/BedsideCover.swift", "Birdi/Views/Bedside/BedsideView.swift", "Birdi/Views/Bedside/SlideToWake.swift", "Birdi/Views/Diagnostics/PreviewsAndTestsView.swift", "Birdi/Views/Editor/SunriseAudioSections.swift", "Birdi/Views/Home/AlarmsHomeView.swift", "Birdi/Views/Home/BedsideNoticeView.swift", "Birdi/Views/Home/NextAlarmCard.swift", "Birdi/Views/Home/NextAlarmCardModel.swift", "Birdi/Views/Settings/AcknowledgementsView.swift", "Birdi/Views/Settings/BedsideSettingsSection.swift", "Birdi/Views/Settings/SettingsView.swift", "BirdiTests/AcknowledgementsTests.swift", "BirdiTests/AlarmKitLabTests.swift", "BirdiTests/AppBundleTests.swift", "BirdiTests/AppServicesTests.swift", "BirdiTests/AudioEngineTests.swift", "BirdiTests/BedsideCoordinatorTests.swift", "BirdiTests/BedsideEntryFlowTests.swift", "BirdiTests/BedsideSessionTests.swift", "BirdiTests/NextAlarmCardModelTests.swift", "BirdiTests/SettingsFlowTests.swift", "BirdiTests/SunriseEngineTests.swift", "BirdiTests/WakeUpPromptCoordinatorTests.swift", "Packages/BirdiCore/Sources/BirdiCore/ActiveAlarm.swift", "Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift", "Packages/BirdiCore/Sources/BirdiCore/AudioLevel.swift", "Packages/BirdiCore/Sources/BirdiCore/BedsideEntry.swift", "Packages/BirdiCore/Sources/BirdiCore/BedsideText.swift", "Packages/BirdiCore/Sources/BirdiCore/ClockDrift.swift", "Packages/BirdiCore/Sources/BirdiCore/RingTracker.swift", "Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift", "Packages/BirdiCore/Sources/BirdiCore/SoundCredits.swift", "Packages/BirdiCore/Sources/BirdiCore/SunriseCurve.swift", "Packages/BirdiCore/Sources/BirdiCore/WakeWindow.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/ActiveAlarmTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/AudioLevelTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideEntryTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideTextTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/ClockDriftTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/RingTrackerTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCreditsTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SunriseCurveTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/WakeWindowTests.swift", "Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift", "Packages/BirdiShared/Tests/BirdiSharedTests/ServiceStubTests.swift", "project.yml", "scripts/check_guards.sh", "scripts/check_sounds.py", "scripts/generate_tones.py", "scripts/make_sounds.py", "scripts/test_check_sounds.py", "scripts/test_generate_tones.py", "scripts/test_make_sounds.py"]
covered_digest: "v4:sha256:1f8070aa2792a25594c2d661e85b6edcce7041798d2f61566a12a375e7944b5e"
behavior_unverified: 4
overrides_applied: 0
gaps:
  - truth: "Every exit path restores the saved brightness exactly, re-enables auto-lock and clears the saved key, including when the app goes to the background (BED-02, D-08, roadmap SC1, plan 02-01 truths 3 and 5)"
    status: failed
    reason: "UIKitScreen only finds a screen while a window scene is foreground-active. At scenePhase .background none is, so setBrightness does nothing. restoreScreen() still removes birdi.bedside.savedBrightness, so launch or foreground recovery cannot repair it. Swiping home or switching apps leaves the screen at the Bedside level. Locking the phone is mitigated because iOS restores the user's brightness after a lock (02-RESEARCH D4)."
    artifacts:
      - path: "Birdi/Services/ScreenControlling.swift"
        issue: "Lines 22-35: screen is nil off the foreground, so setBrightness is a silent no-op"
      - path: "Birdi/Services/BedsideSession.swift"
        issue: "restoreScreen() removes the saved key whether or not the write happened"
      - path: "BirdiTests/BedsideCoordinatorTests.swift"
        issue: "testTheBackgroundEndsBedsideModeAndRestoresTheScreen passes only because FakeScreen accepts writes that the real screen drops"
    missing:
      - "Write through the screen captured at entry, and remove the saved key only when a restore is confirmed, so the .active recovery can finish it"
      - "Make FakeScreen drop writes while it has no foreground screen, and add background and inactive-stop tests"
      - "Check on a device whether iOS accepts a brightness write from the background; if not, decide between restoring on .inactive (and re-dimming on .active) or accepting restore at the next foreground"
  - truth: "Dismissing the alarm restores the pre-Bedside brightness (BED-02, roadmap SC3), also after a phone call suspended Bedside Mode"
    status: failed
    reason: "Same root cause. suspend() runs from .background, so its restore is dropped and the key removed. resume() calls takeScreen(), which reads the still-dimmed value (0, or the ramp level) and saves it as the user's brightness. Slide to Wake then restores that dim value."
    artifacts:
      - path: "Birdi/Services/BedsideSession.swift"
        issue: "takeScreen() overwrites the saved brightness with the current reading on resume"
      - path: "BirdiTests/AudioEngineTests.swift"
        issue: "testSuspendingGivesTheScreenBackAndResumingTakesItAgain assumes the suspend restore reached the screen"
    missing:
      - "On re-entry or resume, prefer a still-stored original brightness over the current reading"
      - "Add a suspend, resume, slide test with a FakeScreen that drops background writes"
behavior_unverified_items:
  - truth: "VoiceOver users get the named action Exit Bedside Mode (02-01)"
    test: "With VoiceOver on, start Bedside Mode, wait until more than 30 seconds into the sunrise, then look for the clock and its actions."
    expected: "Exit Bedside Mode and Show I'm Up are still reachable."
    why_human: "The actions hang on the clock Text, whose opacity reaches 0. SwiftUI may drop it from the accessibility tree. No test renders the view."
  - truth: "When the Bedside alarm stops ringing, however it was stopped, Bedside Mode exits and restores brightness and auto-lock (02-05)"
    test: "Ring in Bedside Mode. Stop it once from AlarmKit's banner and once from the Lock Screen."
    expected: "Bedside Mode closes and the old brightness is back."
    why_human: "If the scene is not foreground-active at the stop, the gap above applies. Tests use a screen that always accepts writes."
  - truth: "When a Birdi alarm starts ringing while Birdi is open, the full-screen Active Alarm view appears (02-08, ACT-04)"
    test: "Open the alarm editor, then Settings, and let an alarm ring while each sheet is up."
    expected: "The Active Alarm view with Slide to Wake appears over the sheet or as soon as the ring starts."
    why_human: "The root fullScreenCover sits above sheets presented by a child view. SwiftUI may refuse or delay it. No test covers presentation."
  - truth: "If the alarm is stopped from AlarmKit's banner or the Lock Screen, the Active Alarm view closes and Bedside Mode exits the same way (02-08)"
    test: "Same as the second item, with the Active Alarm view on screen."
    expected: "The view closes and brightness and auto-lock are restored."
    why_human: "Closing is tested on a fake; the restore depends on the scene state at that moment."
coincidental_reliance_items:
  - truth: "If Birdi was killed while Bedside Mode was on, the next launch or foreground restores the saved brightness and clears the key (02-01)"
    reason: incidental-ordering
    harden: "Holds only if Birdi dies without first passing through .background, which deletes the saved key. Keeping the key until a confirmed restore (gap 1) also fixes this."
---

# Phase 2: Sunrise Engine & Audio Verification Report

**Phase Goal:** The user can start Bedside Mode at night and wake to a screen sunrise and a gentle nature soundscape that finish exactly as the alarm rings, with the final sound library in place.
**Verified:** 2026-12-22T12:22:39Z
**Status:** gaps_found
**Re-verification:** No (initial verification)

## Goal Achievement

The main path (start, black screen, eased sunrise and sound ending at the alarm time, Slide to Wake) exists, is wired and is tested on fakes. One defect breaks BED-02: the user's brightness is lost when Bedside Mode ends or suspends off the foreground. Nothing has run on a physical device, so no screen, audio, battery or AlarmKit behavior is confirmed on hardware.

### Observable Truths: roadmap success criteria

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| SC1 | Bedside Mode entry, dim drifting clock, peek, swipe up, brightness and auto-lock restored on exit, unplugged warning, low-battery exit | FAILED | All present and wired; swipe-up restore works. Background exit does not restore brightness (gap 1). |
| SC2 | Sunrise 1800K to 5500K and 0 to 100% with I'm Up, loop fade-in to max volume on the speaker, call pause and resume, nothing outside Bedside Mode, editor says so | VERIFIED | SunriseCurve, WakeWindow, SunriseEngine, AudioLevel, AudioEngine, SunriseAudioSections; tests in the CI run. Hardware behavior not heard or seen. |
| SC3 | Active Alarm view with Slide to Wake; dismissing restores the pre-Bedside brightness | FAILED | View and stop are wired. After a call suspends and resumes the session, the value restored is the dim one (gap 2). |
| SC4 | 5 loops and 2 tones CC0 or CC BY, license check passes, Acknowledgements credits each, Settings has the Guided Access and uncovered tips | VERIFIED | `check_sounds.py` OK (11 entries); 5 AAC loops of 90.00 s, 2 CAF tones of 20 s, all CC0. The 2 tones are kept generated tones, not recordings, per D-18 and the user's "keep" choice in 02-SOUNDS.md; the roadmap wording "real recordings" is out of date for them. |

### Observable Truths: plan must_haves

| Plan | Truths | Verified | Failed | Behavior unverified | Notes |
|------|--------|----------|--------|---------------------|-------|
| 02-01 | 7 | 4 | 2 (exit funnel restores; background restores) | 1 (VoiceOver exit) | Killed-run recovery is VERIFIED (coincidental-reliance) |
| 02-02 | 7 | 7 | 0 | 0 | |
| 02-03 | 5 | 5 | 0 | 0 | |
| 02-04 | 6 | 6 | 0 | 0 | |
| 02-05 | 4 | 3 | 0 | 1 (stop from banner or Lock Screen restores) | |
| 02-06 | 5 | 5 | 0 | 0 | Kept tones carry a `generated:` source, not the https URL the truth text names |
| 02-07 | 7 | 7 | 0 | 0 | |
| 02-08 | 7 | 5 | 0 | 2 (view appears; external stop) | |
| 02-09 | 7 | 7 | 0 | 0 | The call path keeps the session and sound; its brightness damage is counted under SC3 |
| 02-10 | 7 | 7 | 0 | 0 | |

**Score:** 58/66 truths verified (4 failed, 4 present but behavior-unverified)

### Required Artifacts

`verify.artifacts` passed for all 10 plans: 35/35 artifacts exist and are substantive. Manual reading confirms they are used. No stubs found.

### Key Link Verification

`verify.key-links` reports most links as "Target not referenced in source". It looks for file paths, and Swift files reference types, not paths. Each link was checked by symbol instead and is WIRED:

| From | To | Via | Status |
|------|----|-----|--------|
| NextAlarmCard | BedsideCoordinator | `bedside.requestStart` | WIRED |
| BirdiApp | BedsideCover, BedsideCoordinator | `.bedsideCover`, `recoverIfNeeded`, `handleScenePhase` | WIRED |
| BedsideSession | ScreenControlling | `environment.screen` | WIRED (restore defective off the foreground) |
| SettingsView | BedsideSettingsSection, AboutView, AcknowledgementsView | direct use | WIRED |
| AcknowledgementsView | SoundCredits | `sections(from: services.catalog)` | WIRED |
| BedsideView | ClockDrift | `ClockDrift.offset(forMinute:)` | WIRED |
| BedsideSession | AlarmLibrary | `library.imUp` | WIRED |
| AppServices | AlarmScheduler, BedsideCoordinator | `scheduler.ringObserver` | WIRED |
| BedsideCoordinator | RingTracker | `ringTracker.ingest` | WIRED |
| BedsideSession | SunriseEngine, light service | `update(now:)`, `light.apply` | WIRED |
| BedsideCoordinator | AlarmEngine, WakeUpPromptCoordinator | `engine.stop(id:)`, `setCoverBlocked` | WIRED |
| BedsideSession | AudioEngine, BatteryMonitor | `audio?.update`, `battery.read()` | WIRED |
| AlarmsHomeView | BedsideNoticeView | top inset | WIRED |

### Data-Flow Trace (Level 4)

| Artifact | Data | Source | Status |
|----------|------|--------|--------|
| BedsideView | `session.frame`, `clockOpacity` | stored alarm and scheduler clock via the 1 s tick (`live()` injects the system sleeper) | FLOWING |
| ActiveAlarmView | label, fire date | scheduled entries and SwiftData | FLOWING |
| AcknowledgementsView | credits | bundled `sounds.json` | FLOWING |
| BedsideNoticeView | notice | coordinator, persisted in UserDefaults | FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Manifest and final library rule | `python3 scripts/check_sounds.py` | `sounds.json OK: 11 sounds` | PASS |
| Repo guards (incl. 13 and 14) | `bash scripts/check_guards.sh` | `guards OK` | PASS |
| Script unit tests | `python3 -m unittest discover -s scripts -p 'test_*.py'` | 97 tests OK | PASS |
| Loop and tone formats | `ffprobe` on each file | 90 s AAC loops, 20 s pcm_s16be CAF tones | PASS |
| App tests on final code | log of CI run 51052270682 | 412 tests, 0 failures; commit ce14fe1 has no non-planning diff from HEAD | PASS |
| BirdiCore tests | log of CI run 51052270680 | 325 tests passed | PASS |
| Local Swift build | no Swift toolchain on PATH | not run | SKIP |

### Probe Execution

Step 7c: no probes declared or present.

### Requirements Coverage

All 14 IDs appear in plan frontmatter and match the 14 that REQUIREMENTS.md maps to Phase 2. None are orphaned.

| Requirement | Source plans | Status | Evidence |
|-------------|--------------|--------|----------|
| BED-01 | 01, 04, 10 | SATISFIED (device check pending) | Card button, black cover, dim clock, peek, swipe up |
| BED-02 | 01, 08 | BLOCKED | Gaps 1 and 2. REQUIREMENTS.md marks it Complete; it should be reopened |
| BED-03 | 10 | SATISFIED | Entry gates, below-15% exit, exact message, notice |
| BED-04 | 04 | SATISFIED | ClockDrift, deterministic per minute, within 8 points |
| SUN-01 | 07 | SATISFIED | Eased ramp and I'm Up. Flat wash per D-01; the requirement's word "gradient" is read as change over time |
| SUN-02 | 07 | SATISFIED | Brightness re-applied every tick, tested |
| SUN-03 | 02, 07 | SATISFIED | NoOp service injected, 12 s throttle, no HomeKit rows |
| AUD-01 | 09 | SATISFIED | Loop fades to max volume; guard 14; no audio background mode |
| AUD-02 | 09 | NEEDS HUMAN | `.playAndRecord`, `.defaultToSpeaker`, speaker override unless wired; routing never run on hardware |
| AUD-03 | 09 | SATISFIED on fakes (device check pending) | Pause, resume before T=0, 5 s retry |
| ACT-04 | 05, 08 | SATISFIED (NEEDS HUMAN with a sheet open) | Ring detection and Active Alarm view, tested |
| SND-01 | 03, 06 | SATISFIED | Final 5 loops and 2 tones, all CC0 |
| SET-02 | 02 | SATISFIED | Three paragraphs in Settings |
| SET-03 | 02 | SATISFIED | Settings, About, Acknowledgements from the manifest |

### Code Review Findings (02-REVIEW.md)

All 12 are still marked open in 02-REVIEW-DISPOSITION.md.

| Finding | Does it mean the goal or a requirement is not met? | Severity here |
|---------|-----------------------------------------------------|---------------|
| CR-01 brightness lost off the foreground | Yes. BED-02 is not met. Confirmed by reading the code | BLOCKER |
| WR-01 backgrounding removes a ringing Active Alarm (no session) | No. The view is presented; AlarmKit still offers Stop. Fix before Phase 3, which puts challenges on this view | WARNING |
| WR-02 sliding another alarm ends the session | No. It follows D-11 as written, and needs a second alarm to ring before the awaited one | WARNING |
| WR-03 Active Alarm at brightness 0 with sunrise or screen sunrise off | No requirement text fails, but Slide to Wake is very dim on those settings | WARNING |
| WR-04 Bedside Mode runs for an alarm that is not scheduled, and never ends | No requirement text fails. It can show a sunrise for an alarm that will not ring and leave the screen lit | WARNING |
| WR-05 removed sounds have no migration | SND-01 is met. An upgraded install may get the system tone or a silent Bedside Mode until alarms are re-saved | WARNING (check on the phone) |
| WR-06 VoiceOver may lose Exit and I'm Up | Unproven; recorded as behavior-unverified | WARNING |
| WR-07 cover may not present over a Home sheet | Unproven; could fail ACT-04 in that state | WARNING (human) |
| IN-01 to IN-04 | No | INFO |

### Open item from 02-09: phone call outside the sound window

`handleScenePhase(.background)` suspends only when a session is already suspended or its audio is interrupted. A call before the window, or during the window of an alarm with no pre-alarm sound, therefore ends Bedside Mode if it backgrounds the app. No Home notice is set, so the user gets the alarm but no sunrise or sound, without being told why.

AUD-03 as written is not broken, since no pre-alarm audio is playing to pause. The goal is affected for that night. This needs a user decision: keep the session through a call whenever one is active, show a notice, or accept it. It also depends on the interruption notice arriving before `.background` during the window, which needs a device check.

### Test Quality Audit

No skipped or disabled tests, and no circular expected values were found. One fake is weaker than the real thing: `FakeScreen` writes even with no foreground screen, so the background and suspend tests cannot fail for CR-01. This contributes to the BED-02 blocker.

### Anti-Patterns Found

No `TBD`, `FIXME`, `XXX`, `TODO` or placeholder markers in the phase's source files.

Documentation drift: ROADMAP.md's phase list still says "final 6 loops + 4 tones" for Phase 2.

### Decision Coverage

All trackable CONTEXT.md decisions are honored by shipped artifacts (22/22).

### Human Verification Required

None of these have been run. They remain after the gaps are fixed.

Harvested from the plans' `<human-check>` blocks, quoted as written:

1. (02-01) "Not blocking, done by the user on a build the user chooses to deploy: tap Start Bedside Mode, see black with a dim red clock, swipe up, see the old brightness back and the phone auto-locks again after the usual delay."
2. (02-01) "Not blocking, done by the user on a deployed build: in Bedside Mode pull down Control Center and close it (Bedside stays), then go Home (brightness comes back)." Expected to fail today (gap 1).
3. (02-04) "Not blocking, on a deployed build: tap the Bedside screen, the clock brightens with the alarm time and Swipe up to exit for about 5 seconds, then fades back."
4. (02-04) "Not blocking, on a deployed build: start Bedside Mode on an alarm a few minutes away with sunrise on; once inside the window a tap shows I'm Up (Turn Off Alarm); tapping it leaves Bedside Mode and the alarm does not ring."
5. (02-05) "Not blocking, on a deployed build: start Bedside Mode on an alarm 2 minutes away, let it ring, tap Stop on AlarmKit's banner; Bedside Mode closes and the brightness comes back."
6. (02-06) "Not blocking: `ffplay -nodisp -loop 0 Birdi/Resources/Sounds/gentle_birds.m4a` for two passes, no click at the seam."
7. (02-06) "Not blocking, on a deployed build: set an alarm with each replaced tone one minute out and let it ring; the tone plays (not the system default) and loops until stopped." No tone was replaced; both were kept.
8. (02-06) "Not blocking: play each loop with `ffplay -nodisp -loop 0` for two passes and confirm no click at the seam." 02-SOUNDS.md also flags morning_forest for hiss (29.7 dB of gain).
9. (02-07) "Not blocking, on a deployed build: a 10 minute sunrise alarm, Bedside Mode on, the screen goes from black through deep orange to soft white at full brightness right as the alarm rings."
10. (02-08) "Not blocking, on a deployed build: Bedside Mode on an alarm 2 minutes out; at the ring the Active Alarm view appears over the sunrise with AlarmKit's banner; Slide to Wake stops the ring and the old brightness returns."
11. (02-08) "Not blocking, on a deployed build: with Birdi open and no Bedside Mode, let an alarm ring; the Active Alarm view appears; tap Stop on AlarmKit's banner and the view closes."
12. (02-08) "Not blocking, on a deployed build: Settings, Diagnostics, Previews and tests, Show the Active Alarm screen; with VoiceOver on, double tap Slide to Wake closes it."
13. (02-09) "Not blocking, on a deployed build: Bedside Mode on a 10 minute sunrise alarm with Gentle birds; the sound rises from silence with the light, goes quiet in about a second as the alarm tone starts. Note whether iOS showed a microphone prompt or an orange dot; if it did, tell Claude so the user-approved fallback (.playback plus a Bluetooth warning) can be planned."
14. (02-09) "Not blocking, on a deployed build: with Bluetooth earbuds connected but in their case, the pre-alarm sound plays from the phone speaker; call the phone during the window, the sound pauses, hang up before the alarm time and it comes back softly." Also check the brightness after dismissing (gap 2).
15. (02-10) "Not blocking, on a deployed build with Low Power Mode off: leave Bedside Mode running unplugged near 15 percent; it closes on its own and Home shows the paused notice until Dismiss Notice."
16. (02-10) "Not blocking, on a deployed build: unplugged, tap Start Bedside Mode and see the warning with Start Bedside Mode and Don't Start; with the volume all the way down see Volume is very low."

Added by this verification:

17. **VoiceOver after the clock fades.** See behavior_unverified item 1.
18. **Ring while the editor or Settings is open.** See behavior_unverified item 3.
19. **Stop from the Lock Screen.** Expected: brightness back after unlock. Why human: depends on iOS behavior.
20. **Upgrade over the installed Phase 1 build.** Test: keep existing alarms, especially any with Rising Tone, Bright Birdsong or Light Wind. Expected: each still rings and Bedside Mode plays a sound. Why human: AlarmKit's handling of a deleted tone file is unverified.
21. **A phone call before the sunrise window.** Expected: per the decision requested above.

### Gaps Summary

One root cause produces both gaps. Restoring brightness assumes a foreground screen exists, but two of the paths that restore run when none does, and the saved value is deleted anyway. The fix is small and local to `ScreenControlling.swift`, `BedsideSession.swift` and `FakeScreen`, followed by a device check of whether iOS accepts background writes. The other review findings do not by themselves leave a requirement unmet on the evidence available; WR-07 and the phone-call item need your decision or a device run.

---

_Verified: 2026-12-22T12:22:39Z_
_Verifier: Claude (gsd-verifier)_

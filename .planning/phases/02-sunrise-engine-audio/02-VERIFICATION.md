---
phase: 02-sunrise-engine-audio
verified: 2026-12-26T05:12:03Z
status: passed
score: 94/96 must-haves verified
covered_files: [".github/workflows/deploy.yml", ".planning/phases/02-sunrise-engine-audio/02-01-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-01-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-02-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-02-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-03-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-03-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-04-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-04-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-05-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-05-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-06-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-06-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-07-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-07-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-08-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-08-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-09-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-09-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-10-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-10-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-11-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-11-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-12-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-12-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-13-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-13-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-14-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-14-SUMMARY.md", ".planning/phases/02-sunrise-engine-audio/02-15-PLAN.md", ".planning/phases/02-sunrise-engine-audio/02-15-SUMMARY.md", "Birdi/App/AppServices.swift", "Birdi/App/BirdiApp.swift", "Birdi/Resources/Sounds/forest_stream.m4a", "Birdi/Resources/Sounds/gentle_birds.m4a", "Birdi/Resources/Sounds/morning_forest.m4a", "Birdi/Resources/Sounds/ocean_waves.m4a", "Birdi/Resources/Sounds/soft_rain.m4a", "Birdi/Resources/Sounds/sounds.json", "Birdi/Services/AlarmEngine.swift", "Birdi/Services/AlarmKitEngine.swift", "Birdi/Services/AlarmScheduler.swift", "Birdi/Services/AudioEngine.swift", "Birdi/Services/BatteryMonitor.swift", "Birdi/Services/BedsideCoordinator.swift", "Birdi/Services/BedsideSession.swift", "Birdi/Services/CallObserver.swift", "Birdi/Services/ScreenControlling.swift", "Birdi/Services/SunriseEngine.swift", "Birdi/Services/WakeUpPromptCoordinator.swift", "Birdi/Views/Bedside/ActiveAlarmView.swift", "Birdi/Views/Bedside/ActiveAlarmWindow.swift", "Birdi/Views/Bedside/BedsideCover.swift", "Birdi/Views/Bedside/BedsideView.swift", "Birdi/Views/Bedside/SlideToWake.swift", "Birdi/Views/Diagnostics/PreviewsAndTestsView.swift", "Birdi/Views/Editor/SunriseAudioSections.swift", "Birdi/Views/Home/AlarmsHomeView.swift", "Birdi/Views/Home/BedsideNoticeView.swift", "Birdi/Views/Home/NextAlarmCard.swift", "Birdi/Views/Home/NextAlarmCardModel.swift", "Birdi/Views/Settings/AcknowledgementsView.swift", "Birdi/Views/Settings/BedsideSettingsSection.swift", "Birdi/Views/Settings/SettingsView.swift", "BirdiTests/AcknowledgementsTests.swift", "BirdiTests/ActiveAlarmWindowTests.swift", "BirdiTests/AlarmKitLabTests.swift", "BirdiTests/AppBundleTests.swift", "BirdiTests/AppServicesTests.swift", "BirdiTests/AudioEngineTests.swift", "BirdiTests/BedsideCoordinatorTests.swift", "BirdiTests/BedsideEntryFlowTests.swift", "BirdiTests/BedsideSessionTests.swift", "BirdiTests/NextAlarmCardModelTests.swift", "BirdiTests/SettingsFlowTests.swift", "BirdiTests/SunriseEngineTests.swift", "BirdiTests/WakeUpPromptCoordinatorTests.swift", "Packages/BirdiCore/Sources/BirdiCore/ActiveAlarm.swift", "Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift", "Packages/BirdiCore/Sources/BirdiCore/AudioLevel.swift", "Packages/BirdiCore/Sources/BirdiCore/BedsideEntry.swift", "Packages/BirdiCore/Sources/BirdiCore/BedsideText.swift", "Packages/BirdiCore/Sources/BirdiCore/ClockDrift.swift", "Packages/BirdiCore/Sources/BirdiCore/RingTracker.swift", "Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift", "Packages/BirdiCore/Sources/BirdiCore/SoundCredits.swift", "Packages/BirdiCore/Sources/BirdiCore/SunriseCurve.swift", "Packages/BirdiCore/Sources/BirdiCore/WakeWindow.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/ActiveAlarmTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/AudioLevelTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideEntryTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideTextTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/ClockDriftTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/RingTrackerTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCreditsTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/SunriseCurveTests.swift", "Packages/BirdiCore/Tests/BirdiCoreTests/WakeWindowTests.swift", "Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift", "Packages/BirdiShared/Tests/BirdiSharedTests/ServiceStubTests.swift", "project.yml", "scripts/check_guards.sh", "scripts/check_sounds.py", "scripts/dev_certificate.sh", "scripts/generate_tones.py", "scripts/make_sounds.py", "scripts/test_check_sounds.py", "scripts/test_generate_tones.py", "scripts/test_make_sounds.py"]
covered_digest: "v4:sha256:be918e4480147cb4310f9bcb57b03095309e5c4a365987ae24dd9a3cf68e1344"
behavior_unverified: 2
overrides_applied: 0
re_verification:
  previous_status: human_needed
  previous_score: 92/96
  gaps_closed:
    - "G-02-2 and G-02-17: brightness is back on leaving Birdi (UAT 25, 26)"
    - "G-02-19: pre-alarm sound during a call (UAT 30 to 32)"
    - "G-02-26: going to the background no longer ends Bedside Mode (D-25, 1944f68, UAT 26 retest)"
  gaps_remaining: []
  regressions: []
behavior_unverified_items:
  - truth: "VoiceOver users get the named action Exit Bedside Mode (02-01)"
    test: "UAT 21 (deferred): with VoiceOver on, wait more than 30 seconds into the sunrise."
    expected: "Exit Bedside Mode and Show I'm Up are still reachable."
    why_human: "The actions hang on the clock Text, whose opacity reaches 0. No test renders it."
  - truth: "VoiceOver users can complete Slide to Wake with a double tap (02-08)"
    test: "UAT 12 (deferred): with VoiceOver on, double tap Slide to Wake."
    expected: "The Active Alarm screen closes."
    why_human: "SlideToWake has an accessibilityAction that calls complete(). No test exercises it."
coincidental_reliance_items:
  - truth: "When Bedside Mode ends off the foreground, the brightness is back at the latest when Birdi is next opened (02-11)"
    reason: incidental-ordering
    harden: "Recovery assumes the window scene is foregroundActive when SwiftUI reports .active. Seen working on a phone (UAT 22); nothing in the code enforces it."
human_verification:
  - test: "DEFERRED by the user 2026-12-26, backlog 999.3 (UAT 12): VoiceOver double tap on Slide to Wake."
    expected: "The Active Alarm screen closes."
    why_human: "VoiceOver on a device. Not verified."
  - test: "DEFERRED by the user 2026-12-26, backlog 999.4 (UAT 15): leave Bedside Mode running unplugged near 15 percent, Low Power Mode off."
    expected: "Bedside Mode closes itself and Home shows the paused notice until Dismiss Notice."
    why_human: "Real battery events. Passes in tests with a fake battery; not verified on a phone."
  - test: "DEFERRED by the user 2026-12-26, backlog 999.5 (UAT 21): VoiceOver during the sunrise."
    expected: "Exit Bedside Mode and Show I'm Up are still reachable."
    why_human: "Accessibility tree of a transparent view. Not verified."
  - test: "DEFERRED by the user 2026-12-26, backlog 999.6 (UAT 23): install over the Phase 1 build, keeping alarms that use removed sounds."
    expected: "Each still rings and Bedside Mode plays a sound."
    why_human: "Real upgrade on a phone. No migration exists for removed sounds (WR-05). Not verified."
---

# Phase 2: Sunrise Engine & Audio Verification Report

**Phase Goal:** The user can start Bedside Mode at night and wake to a screen sunrise and a gentle nature soundscape that finish exactly as the alarm rings, with the final sound library in place.
**Verified:** 2026-12-26T05:12:03Z
**Status:** human_needed
**Re-verification:** Yes, after D-25 and the completed phone UAT

## Goal Achievement

No truth failed. The phone checks that were open in the last report now pass. What is left is four checks the user deferred until the app is complete. They are neither verified nor passed, and two of them cover truths that nothing else proves, so the status is not `passed`.

### Changes since the last report

| Change | Check |
|--------|-------|
| 1944f68 (D-25): background suspends Bedside Mode, never ends it | `handleScenePhase` calls `session.suspend()` for any session; `resumeIfSuspended` resumes before the alarm time and exits at or after it. Tests for leaving with no call, after a call and during a call passed in CI run 51898655151. UAT 26 retest passed on that build |
| 2933409: deploy reuses one stored certificate | Not a Phase 2 truth. Deploy run 51899987882 from main succeeded |
| `02-UAT.md` complete | 25 pass, 3 issue (tests 2, 17, 20, gaps resolved and retested in 25 to 29), 4 skipped and deferred |

No code changed after 1944f68 (`git diff 1944f68 HEAD` touches only ROADMAP and UAT).

### Observable Truths: roadmap success criteria

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| SC1 | Entry, dim drifting clock, peek, swipe up, restore on exit, unplugged warning, low-battery exit | VERIFIED | Tests; UAT 1, 3, 16, 25. Low-battery exit is proven only by tests (UAT 15 deferred) |
| SC2 | Sunrise ramp with I'm Up, loop fade-in on the speaker, sound during a call when iOS allows it, nothing outside Bedside Mode | VERIFIED | Tests, guard 14; UAT 9, 13, 30, 31, 32 |
| SC3 | Active Alarm view with Slide to Wake; dismissing restores brightness | VERIFIED | UAT 10, 11, 28, 29 |
| SC4 | 5 loops and 2 tones, license check, Acknowledgements, Settings tips | VERIFIED | `check_sounds.py` OK. The 2 tones are generated, not recordings: the user chose to keep them (D-18) |

SC4 still says "real recordings". Reword it or add an override to close that.

### Observable Truths: plan must_haves and UAT gaps

| Plan | Verified / total | Notes |
|------|------------------|-------|
| 02-01 | 6/7 | VoiceOver exit unverified. "Background exits Bedside Mode" is replaced by D-25 |
| 02-02 to 02-07 | 34/34 | Regression check |
| 02-08 | 6/7 | VoiceOver double tap unverified. The previous report counted it from code alone |
| 02-09, 02-10 | 14/14 | Regression check |
| 02-11 | 6/6 | VERIFIED (coincidental-reliance) for next-open recovery |
| 02-12 | 6/6 | "With no call active, leaving Birdi still ends Bedside Mode" is replaced by D-25 and checked in that form. The earlier reliance on CXCallObserver timing is gone |
| 02-13 to 02-15 | 16/16 | Call and brightness behavior confirmed on the phone |
| UAT gap outcomes | 2/2 | Brightness on leaving; sound during a call |

**Score:** 94/96 truths verified (2 present, behavior-unverified; 0 failed)

### Artifacts, Key Links and Data Flow

Regression check. The only app files changed since the last report are `BirdiApp.swift` (comment), `BedsideCoordinator.swift` and `BedsideSession.swift` (comments apart from the scene-phase branch). Their links to each other are intact and exercised by the passing tests. The earlier artifact, link and data-flow results stand (the one `setCategory` artifact miss in 02-15 is a false alarm).

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| App tests | `gh run view 51898655151 --log` | 437 tests, 0 failures | PASS |
| Package tests | same log | BirdiCore 325, BirdiShared 30 passed | PASS |
| Repo guards | `bash scripts/check_guards.sh` | `guards OK` | PASS |
| Sound manifest | `python3 scripts/check_sounds.py` | 11 sounds OK | PASS |
| Script tests | `python3 -m unittest discover -s scripts` | 97 OK | PASS |
| Local Swift build | no toolchain on Linux | not run | SKIP |

No probes declared.

### Requirements Coverage

| Requirement | Status | Evidence |
|-------------|--------|----------|
| BED-01 | SATISFIED | UAT 1, 3, 18 |
| BED-02 | SATISFIED | UAT 25, 26, 29. REQUIREMENTS.md still shows it unchecked and "Pending"; it can now be marked |
| BED-03 | SATISFIED (phone check of the exit deferred) | Tests; UAT 16 |
| BED-04 | SATISFIED | ClockDrift tests |
| SUN-01, SUN-02, SUN-03 | SATISFIED | Tests; UAT 9 |
| AUD-01, AUD-02, AUD-03 | SATISFIED | Tests; UAT 13, 14, 30 to 32 |
| ACT-04 | SATISFIED | UAT 28, 29 |
| SND-01 | SATISFIED | `check_sounds.py`; UAT 6 to 8 |
| SET-02, SET-03 | SATISFIED | Tests |

### Code Review Findings (02-REVIEW.md)

`02-REVIEW-DISPOSITION.md` still has 14 findings `open` (WR-07 and WR-08 are fixed). None fails a must-have in normal use. The review predates D-25.

| Finding | Note |
|---------|------|
| WR-09 two alarms ringing at once | Can leave one without Slide to Wake, or play sound over its tone |
| WR-01 backgrounding removes a ringing Active Alarm with no session | Still true: that branch is now `setRoute(nil)`. Fix before Phase 3 puts challenges on this view |
| WR-02 sliding another alarm ends the session | The morning sunrise is lost |
| WR-03, WR-04, WR-05, WR-06, WR-10, IN-01 to IN-06 | As recorded |

### Anti-Patterns and Records

| File | Finding | Severity |
|------|---------|----------|
| `02-CONTEXT.md` | Two different decisions are both numbered D-25 (background suspends; Active Alarm window). Renumber one | WARNING |

No `TBD`, `FIXME`, `XXX`, `TODO`, `HACK` or skipped tests in the source.

### Advisory (New Scope, Unevidenced)

None. One behavior to know about: under D-25 a session can stay suspended for a long time. A brightness changed in another app is then overwritten by the older saved value on return, the trade-off already accepted in D-23.

### Human Verification Required

Only the four deferred checks (frontmatter; backlog 999.3 to 999.6). Every other human item has a passing UAT row.

### Gaps Summary

No code gaps. The phase stays `human_needed` until the deferred checks are run, or the two VoiceOver truths are accepted by override.

---

_Verified: 2026-12-26T05:12:03Z_
_Verifier: Claude (gsd-verifier)_

## Acknowledged Gaps

On 2026-12-26 the user set aside UAT tests 12, 15, 21 and 23 until the app is complete (ROADMAP backlog 999.3-999.6) and asked to close the phase. They are not verified. Status moved from human_needed to passed on that basis.

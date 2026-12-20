---
phase: "02"
slug: sunrise-engine-audio
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-20"
---

# Phase 2 — Validation Strategy

> Per-phase validation contract. The per-requirement test map lives in `02-RESEARCH.md` under "Validation Architecture"; the planner copies it into the Per-Task Verification Map below.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (BirdiCore, Linux); XCTest (`BirdiTests`, macOS CI); Python unittest for scripts |
| **Config file** | `Packages/BirdiCore/Package.swift`; `project.yml`; `scripts/test_*.py` |
| **Quick run command** | `bash scripts/swift-test-core.sh` |
| **Full suite command** | quick run + `python3 scripts/check_sounds.py && bash scripts/check_guards.sh`, then macOS CI |
| **Estimated runtime** | ~90 seconds (quick) |

## Sampling Rate

- **After every task commit:** `bash scripts/swift-test-core.sh` (plus script tests when `scripts/` changes)
- **After every plan wave:** full suite, including a green macOS CI run
- **Before `/gsd-verify-work`:** full suite green and the TestFlight device checklist recorded
- **Max feedback latency:** 90 seconds

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 02-01-T1 | 02-01 | 1 | BED-01, BED-02 | T-02-01 | Exit funnel restores saved brightness exactly, auto-lock back on | unit (Swift Testing) + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 (BedsideTextTests, BedsideSessionTests created in task) | ⬜ pending |
| 02-01-T2 | 02-01 | 1 | BED-02 | T-02-01, T-02-02 | Background exits; leftover saved brightness restored on launch and foreground | XCTest | `bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 (BedsideCoordinatorTests created in task) | ⬜ pending |
| 02-01-T3 | 02-01 | 1 | BED-02 | T-02-01 | Guard 13 blocks the deprecated main-screen accessor | guard script | `bash scripts/check_guards.sh` | ✅ | ⬜ pending |
| 02-02-T1 | 02-02 | 1 | SET-03 | T-02-04, T-02-05 | Only https sources become links; spikes never listed | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 (SoundCreditsTests, AcknowledgementsTests created in task) | ⬜ pending |
| 02-02-T2 | 02-02 | 1 | SET-02, SUN-03 | T-02-06 | Settings states the unlocked phone and Guided Access tip; no light rows in the editor | XCTest + grep gate | `bash scripts/check_guards.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-03-T1 | 02-03 | 1 | SND-01 | T-02-07, T-02-09 | Inputs probed before decode; tones over 25 s and bad headers rejected | Python unittest | `python3 -m unittest discover -s scripts -p 'test_*.py' -v`; `python3 scripts/check_sounds.py` | ❌ W0 (test_make_sounds.py created in task) | ⬜ pending |
| 02-03-T2 | 02-03 | 1 | SND-01 | T-02-08 | Only CC0 1.0, CC BY 4.0, CC BY 3.0 candidates listed | file check | `test -f .planning/phases/02-sunrise-engine-audio/02-SOUNDS.md` | ❌ (created in task) | ⬜ pending |
| 02-03-T3 | 02-03 | 1 | SND-01 | T-02-07, T-02-08 | Originals stay outside the repo; licenses re-checked | manual (checkpoint:human-action) | n/a, blocking user step | n/a | ⬜ pending |
| 02-04-T1 | 02-04 | 2 | BED-01 | T-02-11 | Peek never leaves brightness raised after exit | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-04-T2 | 02-04 | 2 | BED-04 | n/a | Drift deterministic, within 8 pt, never repeats | unit (Swift Testing) | `bash scripts/swift-test-core.sh` | ❌ W0 (ClockDriftTests created in task) | ⬜ pending |
| 02-04-T3 | 02-04 | 2 | BED-01 | T-02-10 | I'm Up only inside the window, two-step reveal | XCTest | `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-05-T1 | 02-05 | 2 | ACT-04 | T-02-13 | Ring end exits Bedside and restores the screen | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 (RingTrackerTests created in task) | ⬜ pending |
| 02-05-T2 | 02-05 | 2 | ACT-04 | T-02-12, T-02-13 | Lab alarms never produce ring events; missed alerting still ends once | XCTest | `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-06-T1 | 02-06 | 2 | SND-01 | T-02-15 | Bundled loop resolves and passes the checker | checker + XCTest | `python3 scripts/check_sounds.py`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-06-T2 | 02-06 | 2 | SND-01 | T-02-14 | Replaced tones are LPCM CAF of 25 s or less | Python unittest + checker | `python3 -m unittest discover -s scripts -p 'test_*.py' -v`; `python3 scripts/check_sounds.py` | ✅ | ⬜ pending |
| 02-06-T3 | 02-06 | 2 | SND-01 | T-02-15, T-02-16 | Default checker run requires the complete final library | checker + Python unittest | `python3 scripts/check_sounds.py`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-07-T1 | 02-07 | 3 | SUN-01 | T-02-17 | Eased wash reaches 100 percent and 5500K exactly at T=0 | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 (SunriseCurveTests, WakeWindowTests, SunriseEngineTests created in task) | ⬜ pending |
| 02-07-T2 | 02-07 | 3 | SUN-02 | T-02-17 | Brightness re-applied every tick | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-07-T3 | 02-07 | 3 | SUN-03 | T-02-18 | Light updates throttled to 12 s, fire-and-forget | unit + BirdiShared sim + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-08-T1 | 02-08 | 3 | ACT-04, BED-02 | T-02-19, T-02-20 | Stop only after an 85 percent slide of the ringing id | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 (ActiveAlarmTests created in task) | ⬜ pending |
| 02-08-T2 | 02-08 | 3 | ACT-04 | T-02-21 | Banner stop closes the view; prompt never stacks | XCTest | `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-08-T3 | 02-08 | 3 | ACT-04 | T-02-21 | Preview row touches no real state (guard 12) | guard script + XCTest | `bash scripts/check_guards.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-09-T1 | 02-09 | 4 | AUD-01 | T-02-22 | Loop fades in to max at T=0, out in 1 s; none without a sound | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 (AudioLevelTests, AudioEngineTests created in task) | ⬜ pending |
| 02-09-T2 | 02-09 | 4 | AUD-02, AUD-03 | T-02-23, T-02-24 | Speaker unless wired headphones; resume only before T=0 | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-09-T3 | 02-09 | 4 | AUD-01, AUD-02 | T-02-24, T-02-25 | Guard 14: playback only in AudioEngine.swift, no Bluetooth options, no audio background mode | guard script | `bash scripts/check_guards.sh` | ✅ | ⬜ pending |
| 02-10-T1 | 02-10 | 5 | BED-03 | T-02-26, T-02-27, T-02-28 | Auto-exit below 15 percent unplugged with a persisted notice; unknown never exits | unit + XCTest | `bash scripts/swift-test-core.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 (BedsideEntryTests, BedsideEntryFlowTests created in task) | ⬜ pending |
| 02-10-T2 | 02-10 | 5 | BED-03, BED-01 | T-02-26 | Entry refused below 15 percent; warnings never change the volume | unit + XCTest + guard | `bash scripts/swift-test-core.sh`; `bash scripts/check_guards.sh`; `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |
| 02-10-T3 | 02-10 | 5 | BED-03 | T-02-28 | Removed alarm exits with a notice, I'm Up does not | XCTest | `bash scripts/ci-verify.sh ci-macos.yml` | ✅ | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

## Wave 0 Requirements

- [ ] BirdiCore tests: SunriseCurve, KelvinRGB, WakeWindow, AudioLevel, BatteryGuard, ClockDrift, RingTracker
- [ ] BirdiTests: BedsideSession, BedsideCoordinator, AudioEngine, SunriseEngine, Acknowledgements, plus fakes
- [ ] `scripts/test_check_sounds.py` cases for loop `.m4a`, tone `.caf` and the final-library rule
- [ ] `ServiceStubTests.swift` update for `LightControlService.apply`
- [ ] Guard in `scripts/check_guards.sh`: no `UIScreen.main` in `Birdi/`

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Bluetooth routing, loop seam, brightness restore after force quit, call interrupt and resume, swipe-up vs home indicator, Auto-Brightness, Guided Access copy, ring test per replaced tone | BED-01, AUD-02, AUD-03, SND-01 | Needs a real phone | TestFlight checklist in `02-RESEARCH.md` |

## Validation Sign-Off

- [ ] All tasks have automated verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all missing references
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending

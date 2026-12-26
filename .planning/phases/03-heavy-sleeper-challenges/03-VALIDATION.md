---
phase: "03"
slug: heavy-sleeper-challenges
status: draft
nyquist_compliant: true
wave_0_complete: false
created: "2026-12-26"
---

# Phase 3 — Validation Strategy

> Per-phase validation contract. The per-requirement test map lives in `03-RESEARCH.md` under "Validation Architecture"; the planner fills the Per-Task Verification Map below from it.

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (BirdiCore, BirdiShared); XCTest (`BirdiTests`, macOS CI); Python unittest for scripts |
| **Config file** | `Packages/*/Package.swift`; `project.yml` |
| **Quick run command** | `bash scripts/ci-verify.sh ci-linux.yml` (`bash scripts/swift-test-core.sh` needs podman, which is not installed on this machine) |
| **Full suite command** | `bash scripts/check_guards.sh`, then `bash scripts/ci-verify.sh ci-macos.yml` |
| **Estimated runtime** | about 76 seconds (quick), 8 to 9 minutes (macOS CI) |

## Sampling Rate

- **After every task commit:** quick run command, plus `bash scripts/check_guards.sh`
- **After every plan wave:** full suite, including a green macOS CI run
- **Before `/gsd-verify-work`:** full suite green and the device checks for HS-05, HS-06, HS-09 and HS-13 recorded
- **Max feedback latency:** 90 seconds for BirdiCore, 9 minutes for app code

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 03-01-01 | 01 | 1 | HS-09 | T-03-01 | Probes touch only Lab alarms; the screen stays awake while they run | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ✅ `AlarmKitLabTests.swift` | ⬜ pending |
| 03-01-02 | 01 | 1 | HS-09 | T-03-02 | No push before the user agrees | manual (checkpoint) | none, blocking checkpoint | n/a | ⬜ pending |
| 03-01-03 | 01 | 1 | HS-09 | T-03-02 | Only the approved commit is built | deploy | `bash scripts/ci-verify.sh deploy.yml --main` | n/a | ⬜ pending |
| 03-01-04 | 01 | 1 | HS-09 | - | D-15 gate: PASS or stop and ask | manual (checkpoint) | none, blocking checkpoint | n/a | ⬜ pending |
| 03-02-01 | 02 | 1 | HS-01 | T-03-04 | Stored values out of range are repaired | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `HeavySleeperConfigTests.swift` | ⬜ pending |
| 03-02-02 | 02 | 1 | HS-06 | T-03-04 | Unknown objects fall back to the defaults | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `HeavySleeperConfigTests.swift` | ⬜ pending |
| 03-02-03 | 02 | 1 | HS-07 | T-03-03 | Old, undated and future photos are refused | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `PhotoRulesTests.swift` | ⬜ pending |
| 03-03-01 | 03 | 1 | HS-03 | T-03-05 | Bad samples are ignored | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `ShakeDetectorTests.swift` | ⬜ pending |
| 03-03-02 | 03 | 1 | HS-05 | T-03-05, T-03-36 | Broadcast speech is no attempt; long transcripts stay cheap | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `MantraMatcherTests.swift` | ⬜ pending |
| 03-03-03 | 03 | 1 | HS-04 | - | The button stays inside its field | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `TapChallengeTests.swift` | ⬜ pending |
| 03-04-01 | 04 | 1 | HS-13 | T-03-06 | The intent never completes a challenge | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `AlarmKitEngineTests.swift` | ⬜ pending |
| 03-04-02 | 04 | 1 | HS-13 | T-03-06 | The button shows only with a challenge | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `AlarmKitEngineTests.swift` | ⬜ pending |
| 03-05-01 | 05 | 2 | HS-14, HS-12 | T-03-07, T-03-08 | Never active from 30:00 on | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `ChallengeSessionTests.swift` | ⬜ pending |
| 03-05-02 | 05 | 2 | HS-02, HS-08, HS-10, HS-12, HS-14 | T-03-07, T-03-37 | No record or check round without an alarm that rings or will ring | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `ChallengeSessionTests.swift` | ⬜ pending |
| 03-05-03 | 05 | 2 | HS-08, HS-10, HS-11 | - | Exact copy | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml`<br>`bash scripts/check_guards.sh` | ❌ W0 `ChallengeTextTests.swift` | ⬜ pending |
| 03-06-01 | 06 | 2 | HS-11 | T-03-09 | Reading a state never prompts | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengePermissionTests.swift` | ⬜ pending |
| 03-06-02 | 06 | 2 | HS-03 | T-03-09 | No Motion access requested | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ShakeSourceTests.swift` | ⬜ pending |
| 03-07-01 | 07 | 2 | HS-05 | T-03-10, T-03-11 | No audio or text kept; backups stay audible | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `MantraListenerTests.swift` | ⬜ pending |
| 03-07-02 | 07 | 2 | HS-05 | T-03-10 | No download outside the editor | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `MantraListenerTests.swift` | ⬜ pending |
| 03-08-01 | 08 | 2 | HS-06, HS-07 | T-03-12, T-03-13 | No photo written; bad data is an error | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `PhotoClassifierTests.swift` | ⬜ pending |
| 03-08-02 | 08 | 2 | HS-06 | T-03-12 | Late photos are dropped | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `CameraSourceTests.swift` | ⬜ pending |
| 03-09-01 | 09 | 2 | HS-09, HS-12 | T-03-14, T-03-15 | At most 87 backups, none from T+30 on | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `BackupChainTests.swift` | ⬜ pending |
| 03-09-02 | 09 | 2 | HS-09 | T-03-15 | A next backup always stays scheduled | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml` | ❌ W0 `BackupChainTests.swift` | ⬜ pending |
| 03-09-03 | 09 | 2 | HS-09 | T-03-14 | Ordinary alarms come first | unit (Swift Testing) | `bash scripts/ci-verify.sh ci-linux.yml`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ✅ `ResyncTests.swift` | ⬜ pending |
| 03-10-01 | 10 | 3 | HS-09, HS-12, HS-14 | T-03-14, T-03-38, T-03-39 | Backups displace no ordinary alarm; no record is left when ringing is off or denied; a failed primary keeps its record while backups ring | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `BackupChainSchedulerTests.swift` | ⬜ pending |
| 03-10-02 | 10 | 3 | HS-09, HS-12 | T-03-16, T-03-18, T-03-38, T-03-39 | Unreadable records cancel no backup; a ring during a pass keeps its chain; a finished alarm stays finished when its check goes away | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `BackupChainSchedulerTests.swift` | ⬜ pending |
| 03-10-03 | 10 | 3 | HS-09 | T-03-17 | New alarm first, then cancel the old one | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `BackupChainSchedulerTests.swift` | ⬜ pending |
| 03-11-01 | 11 | 3 | HS-01 | - | Settings survive a round trip | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `HeavySleeperEditorTests.swift` | ⬜ pending |
| 03-11-02 | 11 | 3 | HS-11, HS-05 | T-03-19, T-03-20 | A late answer changes nothing | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `HeavySleeperEditorTests.swift` | ⬜ pending |
| 03-11-03 | 11 | 3 | HS-01, HS-07 | - | At least one object stays chosen | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `HeavySleeperEditorTests.swift` | ⬜ pending |
| 03-12-01 | 12 | 4 | HS-02, HS-09 | T-03-23 | Only the full count completes | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeCoordinatorTests.swift` | ⬜ pending |
| 03-12-02 | 12 | 4 | HS-13, HS-14 | T-03-21, T-03-38 | The ring is not silenced by itself; no challenge without alarm permission | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeCoordinatorTests.swift` | ⬜ pending |
| 03-12-03 | 12 | 4 | HS-09 | T-03-22 | Only the next backup is cancelled | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeCoordinatorTests.swift` | ⬜ pending |
| 03-13-01 | 13 | 5 | HS-02, HS-04 | T-03-24 | No Slide to Wake for Heavy Sleeper | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeWindowTests.swift` | ⬜ pending |
| 03-13-02 | 13 | 5 | HS-03, HS-04 | - | Shake to Undo is restored | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeWindowTests.swift` | ⬜ pending |
| 03-13-03 | 13 | 5 | HS-08 | T-03-24, T-03-25 | A stale hold does nothing | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeWindowTests.swift` | ⬜ pending |
| 03-14-01 | 14 | 5 | HS-14 | T-03-26, T-03-27 | Every change refused; the lock ends itself | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeLockTests.swift` | ⬜ pending |
| 03-14-02 | 14 | 5 | HS-12 | T-03-26, T-03-38 | Ring setting and check answer are guarded; a removed check starts no round | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeLockTests.swift` | ⬜ pending |
| 03-14-03 | 14 | 5 | HS-02 | T-03-26 | A refused save keeps the draft | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeLockTests.swift` | ⬜ pending |
| 03-15-01 | 15 | 6 | HS-05 | T-03-28, T-03-29, T-03-36 | No transcript kept or shown; a television holds off no backup | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `MantraPhotoFlowTests.swift` | ⬜ pending |
| 03-15-02 | 15 | 6 | HS-06, HS-07 | T-03-28, T-03-29 | Photo dropped after the check | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `MantraPhotoFlowTests.swift` | ⬜ pending |
| 03-15-03 | 15 | 6 | HS-05, HS-06 | - | Trials change no real state | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `MantraPhotoFlowTests.swift` | ⬜ pending |
| 03-16-01 | 16 | 6 | HS-10 | T-03-30, T-03-31 | Marked once, fixed texts only, no notification without its alarm | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengeCoordinatorTests.swift` | ⬜ pending |
| 03-16-02 | 16 | 6 | HS-11 | T-03-30 | No prompt at the alarm | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `ChallengePermissionTests.swift` | ⬜ pending |
| 03-17-01 | 17 | 7 | HS-02, HS-07 | T-03-32, T-03-33 | I'm Up refused without the challenge | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ❌ W0 `EarlyChallengeTests.swift` | ⬜ pending |
| 03-17-02 | 17 | 7 | HS-14 | T-03-32 | No I'm Up or skip while locked | XCTest | `bash scripts/check_guards.sh`<br>`bash scripts/ci-verify.sh ci-macos.yml` | ✅ `NextAlarmCardModelTests.swift` | ⬜ pending |
| 03-18-01 | 18 | 8 | HS-13 | T-03-34 | No push before the user agrees | manual (checkpoint) | none, blocking checkpoint | n/a | ⬜ pending |
| 03-18-02 | 18 | 8 | HS-13 | T-03-34 | Only the approved commit is built | deploy | `bash scripts/ci-verify.sh deploy.yml --main` | n/a | ⬜ pending |
| 03-18-03 | 18 | 8 | HS-03, HS-05, HS-06, HS-07, HS-09, HS-10, HS-11, HS-13 | T-03-35 | Words only, no photos | manual (checkpoint) | none, blocking checkpoint | n/a | ⬜ pending |

*❌ W0: the file does not exist yet. The task writes it first, before the code it tests; there is no separate Wave 0 plan.*

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

## Wave 0 Requirements

- [ ] Every test file named in the `03-RESEARCH.md` requirements map
- [ ] Fakes for motion, listening, camera, classifier and permissions
- [ ] AlarmKit Lab chain probe

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Untouched 60 s chain stays audible on a locked phone (D-15, first) | HS-09 | Needs a real phone | Probes P1 to P6 in `03-RESEARCH.md` |
| Microphone prompt, no speech prompt, listening after a ring | HS-05 | Needs a real phone | `03-RESEARCH.md` Pattern 5 |
| Real household objects are recognized | HS-06 | Needs a camera | `03-RESEARCH.md` Pattern 7 |
| Photo picker opens over the challenge during a ring; an old photo is refused, a new one accepted | HS-07 | Needs a real ring, the Camera app and a photo library | Plan 03-18, checks 6, 16 and 17 |
| Camera access turned off after the alarm was set: Home notice, then Tap with the camera message at the ring, no prompt | HS-11 | Needs iOS Settings and a real ring | Plan 03-18, checks 18 to 20 |
| "Open challenge" from the Lock Screen after a force-quit | HS-13 | Needs a real phone | Probe P4 |

## Validation Sign-Off

- [x] All tasks have automated verify or Wave 0 dependencies (45 auto tasks; the 4 human checkpoints are manual by design)
- [x] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all missing references (open: there is no separate Wave 0, each task writes its missing test file first)
- [x] `nyquist_compliant: true` set in frontmatter

**Approval:** pending

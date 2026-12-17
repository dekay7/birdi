---
phase: "1"
slug: "core-alarm-engine-local-data"
# status lifecycle: draft (seeded by plan-phase) → validated (set by validate-phase §6)
# audit-milestone §5.5 distinguishes NOT-VALIDATED (draft) from PARTIAL (validated + nyquist_compliant: false) (#2117)
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-17"
---

# Phase 1 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing on Swift 6.2 (BirdiCore, Linux); Swift Testing / XCTest in app test targets (macOS CI); Python `unittest` for scripts |
| **Config file** | `Packages/BirdiCore/Package.swift` (none yet — Wave 0 installs) |
| **Quick run command** | `podman run --rm -v "$PWD/Packages/BirdiCore":/w:Z docker.io/library/swift:6.2 bash -c 'cp -r /w /tmp/p && cd /tmp/p && swift test'` |
| **Full suite command** | quick run + `python3 -m unittest discover scripts` locally; macOS CI `xcodegen generate && xcodebuild test -scheme Birdi -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO` via GitHub Actions |
| **Estimated runtime** | ~90 seconds local (Linux); ~10 minutes macOS CI |

---

## Sampling Rate

- **After every task commit:** Run the BirdiCore quick run command (plus Python tests when `scripts/` changes)
- **After every plan wave:** Run the full suite, including a green macOS CI run once the remote exists
- **Before `/gsd-verify-work`:** Full suite must be green, a TestFlight build installed, device checks done
- **Max feedback latency:** 120 seconds local

---

## Per-Task Verification Map

Filled in by the planner per task; requirement-level map below is the contract.

| Requirement | Test Type | Automated Command | File Exists | Status |
|-------------|-----------|-------------------|-------------|--------|
| FND-01 | CI smoke | `xcodegen generate && xcodebuild -list` | ❌ W0 | ⬜ pending |
| FND-02 | unit (Linux) | quick run command | ❌ W0 | ⬜ pending |
| FND-03 | CI | GitHub Actions run green | ❌ W0 | ⬜ pending |
| FND-04 | unit (Python) | `python3 -m unittest discover scripts` | ❌ W0 | ⬜ pending |
| FND-05 | manual + CLI | `gh secret list` shows the API key secrets | n/a | ⬜ pending |
| FND-06 | CI deploy + manual | `gh run view` green; build visible in TestFlight | n/a | ⬜ pending |
| FND-07 | manual device | spike results file written | n/a | ⬜ pending |
| DATA-01..06 | unit (macOS CI) / compile | `xcodebuild test` BirdiSharedTests | ❌ W0 | ⬜ pending |
| SCHED-01, 02, 03, 05, 06 | unit (Linux) | quick run command | ❌ W0 | ⬜ pending |
| SCHED-04, SCHED-07 | CI plist check + manual | `plutil -extract` checks | ❌ W0 | ⬜ pending |
| ACT-01..03 | unit (Linux) | quick run command | ❌ W0 | ⬜ pending |
| CHK-01..02 | unit (Linux) | quick run command | ❌ W0 | ⬜ pending |
| HOME-01..03, EDIT-01..02, SET-01 | build + manual simulator | CI build | n/a | ⬜ pending |
| WGT-01 | CI build | `xcodebuild build` for simulator | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

Required Linux cases: US spring-forward/fall-back (America/New_York), southern-hemisphere zone, Asia/Kolkata, time zone change, repeat masks Sunday=1..Saturday=7, one-time time already passed, alarm at exactly `now`, 14-day window boundary, skip then edit clears skip (D-02), skip then undo (D-01), sunrise-off 30-minute window (D-03), soonest occurrence across alarms (D-04).

---

## Wave 0 Requirements

- [ ] `Packages/BirdiCore/Package.swift` and test target (tools-version 6.2)
- [ ] `scripts/test_check_sounds.py` and fixtures for NC, ND, missing, unlisted, unknown license
- [ ] `project.yml` with test targets `BirdiTests`, `BirdiSharedTests`
- [ ] `.github/workflows/ci-linux.yml`, `ci-macos.yml`, `deploy.yml`
- [ ] Linux-only import guard for BirdiCore (no Apple-only frameworks)

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| App IDs, App Store Connect record, API key | FND-05 | Apple account actions | Register in developer portal / App Store Connect; add GitHub secrets |
| TestFlight install | FND-06 | Physical device | Install build from TestFlight on the user's iPhone |
| AlarmKit tone/limit spike | FND-07 | Device-only behavior | Run spike checklist from RESEARCH.md; record results |
| Rings while locked with Lock Screen alert | Success criterion 4 | Device-only | Set alarm, lock phone, close app, confirm ring + tone + alert |
| Time zone change / days unopened | Success criterion 5 | Device-only, multi-day | Change TZ, leave app unopened several days, confirm correct local ring |
| Alarms Home / Editor / Settings walkthrough | HOME-01..03, EDIT-01..02, SET-01 | UI behavior | Simulator or device walkthrough |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 120s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending

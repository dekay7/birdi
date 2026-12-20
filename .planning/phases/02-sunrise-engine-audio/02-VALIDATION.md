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
| TBD by planner | | | | | | | | ❌ W0 | ⬜ pending |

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

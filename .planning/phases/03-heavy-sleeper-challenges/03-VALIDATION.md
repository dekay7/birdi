---
phase: "03"
slug: heavy-sleeper-challenges
status: draft
nyquist_compliant: false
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
| Filled in by the planner | | | | | | | | | ⬜ pending |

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
| "Open challenge" from the Lock Screen after a force-quit | HS-13 | Needs a real phone | Probe P4 |

## Validation Sign-Off

- [ ] All tasks have automated verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all missing references
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending

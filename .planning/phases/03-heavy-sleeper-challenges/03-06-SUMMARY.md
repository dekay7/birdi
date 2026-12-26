---
phase: 03-heavy-sleeper-challenges
plan: 06
subsystem: ios
tags: [swift, avfoundation, coremotion, permissions, info-plist, xctest]
requires:
  - phase: 03-03
    provides: "ShakeDetector"
provides:
  - "ChallengePermissionReading with SystemChallengePermissions and FakeChallengePermissions"
  - "ShakeSampling with CoreMotionShakeSource and FakeShakeSource"
  - "Camera, microphone and speech usage texts, checked in the built app by CI"
affects: [challenge-coordinator, heavy-sleeper-editor]
actuals:
  tokens: 4362
  tasks: 2
  commits: 4
commits: 4
plan_head_before: fd1cac6b1635a59248ce606cc22c438f866091c6
plan_head_after: 0e22ef671312d347a4ad1b3e48dc8d3fb842fb10
tech-stack:
  added: []
  patterns: ["System calls are injected closures, so tests can count the prompts"]
key-files:
  created:
    - Birdi/Services/Challenges/ChallengePermissions.swift
    - Birdi/Services/Challenges/ShakeSource.swift
    - BirdiTests/ChallengePermissionTests.swift
    - BirdiTests/ShakeSourceTests.swift
  modified:
    - BirdiTests/AppBundleTests.swift
    - project.yml
    - .github/workflows/ci-macos.yml
key-decisions:
  - "03-06: FakeChallengePermissions.requested records every request call, so a test can show nothing asked at ring time"
requirements-completed: [HS-03, HS-11]
coverage:
  - id: D1
    description: "Camera and microphone access is read silently and asked for once"
    requirement: "HS-11"
    verification:
      - kind: unit
        ref: "BirdiTests/ChallengePermissionTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "The built app has the three usage texts"
    requirement: "HS-11"
    verification:
      - kind: unit
        ref: "BirdiTests/AppBundleTests.swift#testChallengeUsageDescriptionsArePresent"
        status: pass
    human_judgment: false
  - id: D3
    description: "Accelerometer samples at 50 Hz on the main actor"
    requirement: "HS-03"
    verification:
      - kind: unit
        ref: "BirdiTests/ShakeSourceTests.swift"
        status: pass
    human_judgment: true
    rationale: "The simulator has no accelerometer; the real source is checked on the phone in plan 03-18"
duration: 30min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 06: Permissions and motion seams Summary

**Camera and microphone access and accelerometer samples now sit behind tested seams, and the app carries an honest reason text for each prompt.**

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Permissions and texts | 180c553 | 3dac825 |
| 2 Motion samples | 43e2b4c | 0e22ef6 |

## Verification

- ci-macos 51984393121 (RED 1): 456 app tests, 16 failures in the new tests.
- ci-macos 51985600794 (GREEN 1 and RED 2): 461 app tests, 3 failures, all in `ShakeSourceTests`. 434 BirdiCore and 30 BirdiShared tests passed.
- ci-macos 51986486495 (final): 461 app, 434 BirdiCore, 30 BirdiShared tests, 0 failures. The log prints all four usage texts.
- `scripts/check_guards.sh`: guards OK.

## Deviations from Plan

None. Run 51985600794 served as both the tracer check for Task 1 and the RED run for Task 2.

## Self-Check: PASSED

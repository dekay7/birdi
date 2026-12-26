---
phase: 03-heavy-sleeper-challenges
plan: 04
subsystem: ios
tags: [swift, alarmkit, appintents, xctest]
requires: []
provides:
  - "OpenChallengeIntent and ChallengeLaunch"
  - "\"Open challenge\" secondary button on alerts with metadata.hasChallenge"
affects: [challenge-coordinator, heavy-sleeper-editor]
actuals:
  tokens: 1833
  tasks: 2
  commits: 4
commits: 4
plan_head_before: c9233cbcf2b2b3eb732a5de06cf5aa2a8e6349ff
plan_head_after: 38cb0fd12e56ead0355dd34d2162081a16c5c7ba
tech-stack:
  added: []
  patterns: ["An App Intent only leaves a request in a holder; the app decides what it means"]
key-files:
  created:
    - Birdi/Intents/OpenChallengeIntent.swift
    - BirdiTests/AlarmKitEngineTests.swift
  modified:
    - Birdi/Services/AlarmKitEngine.swift
key-decisions: []
requirements-completed: [HS-13]
coverage:
  - id: D1
    description: "The intent leaves one request and does nothing else"
    requirement: "HS-13"
    verification:
      - kind: unit
        ref: "BirdiTests/AlarmKitEngineTests.swift#testTheIntentLeavesItsAlarmIDAsARequest"
        status: pass
    human_judgment: false
  - id: D2
    description: "Alerts with a challenge carry the button, ordinary alerts do not"
    requirement: "HS-13"
    verification:
      - kind: unit
        ref: "BirdiTests/AlarmKitEngineTests.swift#testAnAlarmWithAChallengeHasTheOpenChallengeButton"
        status: pass
      - kind: unit
        ref: "BirdiTests/AlarmKitEngineTests.swift#testAnOrdinaryAlarmHasNoSecondButton"
        status: pass
    human_judgment: false
  - id: D3
    description: "The button works from the Lock Screen"
    requirement: "HS-13"
    verification: []
    human_judgment: true
    rationale: "Device check, probe P4 in plan 03-18"
duration: 39min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 04: Open challenge button Summary

**A Heavy Sleeper alert now offers "Open challenge"; the tap reaches Birdi as a request that by itself decides nothing.**

Nothing reads the request yet (plan 03-12), and no alarm has `hasChallenge` until the editor section exists. `requirements-completed` copies the plan's list; HS-13 still needs the device check.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Intent and request | 70124d0 | 0f119c7 |
| 2 Alert button | 165dc4a | 38cb0fd |

## Verification

- ci-macos 51977643630 (RED 1): 446 app tests, 5 failures in the 3 new tests.
- ci-macos 51979620613 (GREEN 1 and RED 2): 448 app tests, 1 failure (the button test); 386 BirdiCore and 30 BirdiShared tests passed.
- ci-macos 51980852522 (final): 448 app, 386 BirdiCore, 30 BirdiShared tests, 0 failures.
- `scripts/check_guards.sh`: guards OK. No `.stop(` or `.cancel(` in the intent file.

The XCTest console format is not supported by `check tdd-red-evidence`, so the two RED runs were checked by reading the failure lines.

## Deviations from Plan

None in the code. Run 51979620613 served as both the tracer check for Task 1 and the RED run for Task 2.

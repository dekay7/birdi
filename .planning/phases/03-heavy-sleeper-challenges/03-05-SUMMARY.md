---
phase: 03-heavy-sleeper-challenges
plan: 05
subsystem: core
tags: [swift, birdicore, heavy-sleeper, state, copy]
requires:
  - phase: 03-02
    provides: "HeavySleeperConfig.normalized(), PhotoObjectCatalog.pick"
provides:
  - "ChallengeSession, HeavyOccurrence, ChallengeSessions (active, isLocked, nextMoment, newlyExhausted, synced, matched)"
  - "ChallengeText: all challenge, editor, lock and notice copy"
affects: [challenge-coordinator, heavy-sleeper-editor, scheduler]
actuals:
  tokens: 14864
  tasks: 3
  commits: 6
commits: 6
plan_head_before: 8f73ca98966ecad82332dba5e19566c42d0e24c7
plan_head_after: 530c380b71307f2c9003feae891bb582907a02ec
tech-stack:
  added: []
  patterns: ["One stored record and the caller's moment decide everything about a challenge"]
key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/ChallengeSession.swift
    - Packages/BirdiCore/Sources/BirdiCore/ChallengeText.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ChallengeSessionTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ChallengeSessionRulesTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ChallengeTextTests.swift
  modified: []
key-decisions:
  - "03-05: ChallengeSession.checkRoundStartedAt marks a started Wake-Up Check round, so starting it again keeps the progress"
requirements-completed: [HS-02, HS-08, HS-10, HS-11, HS-12, HS-14]
coverage:
  - id: D1
    description: "Unfinished, locked and next-moment rules"
    requirement: "HS-14"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ChallengeSessionTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "Attempts, fallback to Tap, 30 minute end, check round, synced and matched"
    requirement: "HS-10"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ChallengeSessionRulesTests.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "Challenge copy"
    requirement: "HS-11"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ChallengeTextTests.swift"
        status: pass
    human_judgment: false
duration: 14min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 05: Challenge session and copy Summary

**One stored record of a Heavy Sleeper occurrence now decides whether its challenge is unfinished, and all challenge copy sits in one tested file.**

Nothing in the app uses either yet (plans 03-10 and 03-12). `requirements-completed` copies the plan's list; the UI for these requirements is still to come.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Record and active rule | 65c7394 | b506948 |
| 2 Attempts, expiry, synced, matched | 6245db5 | ae4edde |
| 3 Copy | 14e0a5a | 530c380 |

## Verification

- ci-linux RED: 51982612318 (400 tests, 16 issues), 51983305637 (428, 66 issues), 51983799756 (434, 29 issues). An earlier run, 51983131675, failed to compile the new tests and is not RED evidence.
- ci-linux GREEN: 51982821281 (400), 51983574895 (428), 51984061544 (434). All passed, with 97 script tests.
- `scripts/check_guards.sh`: guards OK.
- RED runs were checked by reading the failure lines, not with `check tdd-red-evidence`.

## Deviations from Plan

**1. [Rule 1 - Bug] Extra stored field `checkRoundStartedAt`**
- The listed fields cannot tell a started check round from an unstarted one while `completedAt` stays, so a second `startCheckRoundIfNeeded` would wipe the progress made in the round.

**2. [Choices the plan left open]**
- `attempt` starts a due check round itself, and `complete` does nothing from the deadline on.
- An edit of an alarm that has not rung resets progress only when the challenge type changed.
- The rules tests are in a second file, `ChallengeSessionRulesTests.swift`.

## Self-Check: PASSED

All five files exist and the six commits are on gsd/phase-01.

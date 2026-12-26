---
phase: 03-heavy-sleeper-challenges
plan: 09
subsystem: core
tags: [swift, birdicore, alarmkit, backup-chain, resync]
requires:
  - phase: 03-01
    provides: "03-PROBE.md, Result: PASS (Part A)"
  - phase: 03-02
    provides: "HeavySleeperConfig"
provides:
  - "BackupChain (slots, backups, nextToCancel) and ChainSource"
  - "OccurrenceKind.backup, AlarmSpec.heavySleeperEnabled"
  - "ScheduledOccurrence.signature and wasScheduledWithChallenge, ResyncPlan.toReplace, alarmSignature"
affects: [alarm-scheduler, challenge-coordinator]
actuals:
  tokens: 8029
  tasks: 3
  commits: 6
commits: 6
plan_head_before: f0304fb19caaa4f4f3cdd3922da05042e6aed6c1
plan_head_after: 5b5ff74a74c9b16cb4720c196bdaf9104197c2d6
tech-stack:
  added: []
  patterns: ["The chain is only ever cancelled from, never rescheduled"]
key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/BackupChain.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/BackupChainTests.swift
  modified:
    - Packages/BirdiCore/Sources/BirdiCore/Occurrence.swift
    - Packages/BirdiCore/Sources/BirdiCore/Reconcile.swift
    - Packages/BirdiCore/Sources/BirdiCore/Resync.swift
    - Packages/BirdiCore/Sources/BirdiCore/AlarmSpec.swift
    - Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ResyncTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ChallengeSessionRulesTests.swift
key-decisions:
  - "03-09: the cancel lead stays at the planned 10 s; the cancel-lead probe P5 has not been run"
requirements-completed: [HS-09, HS-12]
coverage:
  - id: D1
    description: "Which backups exist: slots, collisions, three chains, cancelled slots"
    requirement: "HS-09"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/BackupChainTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "Pause by cancelling the next backup, simulated over 4000 mornings"
    requirement: "HS-09"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/BackupChainTests.swift#in4000MorningsTheRingsResumeOneToTwoMinutesAfterProgressStops"
        status: pass
    human_judgment: true
    rationale: "The simulation assumes AlarmKit fires on time and a cancel 10 s ahead works; P5 is not run"
  - id: D3
    description: "Signatures and replacements in the resync plan"
    requirement: "HS-12"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ResyncTests.swift"
        status: pass
    human_judgment: false
duration: 20min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 09: Backup chain Summary

**BirdiCore now names every backup alarm, the one to cancel while the user is busy, and the scheduled alarms an edit has made out of date.**

The app does not use any of it yet (plan 03-10). `desiredOccurrences` produces no backups, and `resyncPlan` without signatures gives the same plan as before.

## Probe

`03-PROBE.md` says `Result: PASS`, from Part A (P1) only. **P5, the cancel-lead probe, has not been run**, so `BackupChain.lead` is the planned 10 s and not a measured value. P2, P3 and P6 are not reported either.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Slots and limits | 39c5bf2 | 4869445 |
| 2 Pause rule | 7450568 | d7d0907 |
| 3 Signatures | f46bf69 | 5b5ff74 |

## Verification

- ci-linux RED: 51995557726 (447 tests, 23 issues), 51995990371 (452, 3877 issues), 51996666189 (460, 12 issues).
- ci-linux GREEN: 51995777824 (447), 51996452821 (452), 51996884151 (460). All passed.
- ci-linux 51996212511 (452, 1979 issues) failed because of the test, see below.
- ci-macos 51997093583 (final): 490 app, 460 BirdiCore, 30 BirdiShared tests, 0 failures.
- `scripts/check_guards.sh`: guards OK.
- The ci-macos runs that the ci-linux snapshot pushes also start were cancelled to keep the macOS queue short.

## Deviations from Plan

**1. [Rule 1 - Bug] The simulation stopped checking after the last attempt**
- **Issue:** its loop ended with the attempts, so later slots that should have been cancelled "rang" after less than 60 s. The pause rule was right.
- **Fix:** it checks every second until the kill or T+30. In commit d7d0907.

**2. [Choices]** A chain with no slot left takes none of the three places. A cancelled slot of any source is quiet in every chain.

## Self-Check: PASSED

---
phase: 03-heavy-sleeper-challenges
plan: 10
subsystem: scheduling
tags: [swift, alarmkit, backup-chain, resync, userdefaults]
requires:
  - phase: 03-05
    provides: "ChallengeSession, ChallengeSessions.synced/matched"
  - phase: 03-09
    provides: "BackupChain, alarmSignature, ResyncPlan.toReplace"
provides:
  - "ChallengeSessionStore (birdi.challengeSessions.v1)"
  - "AlarmScheduler.challengeSessions, randomSource, removeCheck(_:)"
  - "Chains and records in the resync; replacement of outdated alarms"
  - "EngineCall, FakeAlarmEngine.calls, beforeLiveRead, onSchedule, failureForRequest"
affects: [challenge-coordinator, app-services]
actuals:
  tokens: 14436
  tasks: 3
  commits: 6
commits: 6
plan_head_before: 2b11e013638611f1928c03a8ebff60c56eb3343f
plan_head_after: 86f15534f51c268100951136f905358f5a6a5c82
tech-stack:
  added: []
  patterns: ["Records follow the schedule store after every way out of a pass", "New alarm first, then cancel the old one"]
key-files:
  created:
    - Birdi/Services/ChallengeSessionStore.swift
    - BirdiTests/ChallengeSessionStoreTests.swift
    - BirdiTests/BackupChainSchedulerTests.swift
  modified:
    - Birdi/Services/AlarmScheduler.swift
    - Birdi/Services/AlarmEngine.swift
    - BirdiTests/ResyncSafetyTests.swift
key-decisions:
  - "03-10: a primary or check refused at the AlarmKit limit evicts the latest backup of a chain that has not started, and is tried again"
  - "03-10: the check alarm carries the challenge flag only while the scheduler has a record store"
requirements-completed: [HS-09, HS-12]
coverage:
  - id: D1
    description: "Chains and records scheduled with a Heavy Sleeper alarm, kept through resyncs, failed reads, ring off and denied permission"
    requirement: "HS-09"
    verification:
      - kind: unit
        ref: "BirdiTests/BackupChainSchedulerTests.swift"
        status: pass
    human_judgment: true
    rationale: "Fake engine only; no real alarm gets a chain until plan 03-12 sets the hook, and plan 03-18 checks on the phone"
  - id: D2
    description: "Outdated alarms are replaced, new one first"
    requirement: "HS-12"
    verification:
      - kind: unit
        ref: "BirdiTests/BackupChainSchedulerTests.swift#testAReplacementIsScheduledBeforeTheOldAlarmIsCancelled"
        status: pass
    human_judgment: false
duration: 46min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 10: Scheduler chains and challenge records Summary

**The scheduler now keeps a Heavy Sleeper alarm, its Wake-Up Check and up to three backup chains in AlarmKit, with a record per occurrence, and replaces edited alarms without a gap.**

`challengeSessions` is nil in the app, so no real alarm gets a chain yet (plan 03-12 sets it).

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Chain and record | 6ebbbf2 | 5ed5cbe |
| 2 Chain survives resyncs | ed4000b | f2e444a |
| 3 Replacement | 80149d0 | 86f1553 |

## Verification

- ci-macos 51998466228 (RED 1): 513 app tests, 21 failures.
- ci-macos 52000083221 (GREEN 1, RED 2): 529 app tests, 14 failures, all Task 2.
- ci-macos 52001826329 (GREEN 2, RED 3): 534 app tests, 20 failures, all Task 3.
- ci-macos 52003105421 (final): 534 app, 460 BirdiCore, 30 BirdiShared tests, 0 failures.
- ci-linux 52003105360 (same snapshot): passed.
- Runs 51999668465 and 52001270777 did not compile because of mistakes in the new tests; fixed before the next run.
- `scripts/check_guards.sh`: guards OK.

## Deviations from Plan

**1. [Rule 2 - Missing critical] Backups give way to a new alarm**
- **Found during:** Task 1
- **Issue:** backups of an earlier pass can fill AlarmKit's limit, so a newly saved ordinary alarm would be refused.
- **Fix:** on `maximumLimitReached` for a primary or check, the latest backup of a chain that has not started is cancelled and the alarm is tried again. Test `testBackupsGiveWayToANewOrdinaryAlarm`. Commit 5ed5cbe.

**2. [Choice]** `FakeAlarmEngine.failureForRequest`, `beforeLiveRead` and `onSchedule` were added for the tests.

**3. [Choice]** `removeCheck` adds no new backup when the saved alarms cannot be read; the next pass adds it.

## Known gaps

- `removeCheck` has no caller yet; a later plan uses it.

## Self-Check: PASSED

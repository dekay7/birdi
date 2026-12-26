---
phase: 03-heavy-sleeper-challenges
plan: 12
subsystem: coordination
tags: [swift, swiftui, heavy-sleeper, bedside, alarmkit]
requires:
  - phase: 03-04
    provides: "ChallengeLaunch"
  - phase: 03-10
    provides: "ChallengeSessionStore, AlarmScheduler.challengeSessions"
  - phase: 03-11
    provides: "ChallengeEnvironment"
provides:
  - "ChallengeCoordinator, ChallengeScreen, ChallengeResult, AppServices.challenges"
  - "BedsideRoute.challenge, ActiveAlarmInfo.challenge"
  - "Backup chains are on in the app"
affects: [challenge-screens]
actuals:
  tokens: 14555
  tasks: 3
  commits: 6
commits: 6
plan_head_before: 05299d91f0e7f24077ae241a41148041d397c8bb
plan_head_after: 1181497e5f7f6269c663d58c9cfed215751d67b4
tech-stack:
  added: []
  patterns: ["Auto-lock: a Bedside session asks a closure whether a challenge still needs the screen", "A Task that resyncs holds the whole services graph, not only the scheduler"]
key-files:
  created:
    - Birdi/Services/ChallengeCoordinator.swift
    - BirdiTests/ChallengeCoordinatorTests.swift
  modified:
    - Birdi/App/AppServices.swift
    - Birdi/App/BirdiApp.swift
    - Birdi/Services/BedsideCoordinator.swift
    - Birdi/Services/BedsideSession.swift
    - Birdi/Services/Challenges/ChallengeEnvironment.swift
    - BirdiTests/BedsideCoordinatorTests.swift
key-decisions:
  - "03-12: records that cannot be read are never written over at finishing; the shown challenge still ends"
requirements-completed: [HS-02, HS-09, HS-13, HS-14]
coverage:
  - id: D1
    description: "Ring, start, finish, and the chain cancelled, with one WakeRecord"
    requirement: "HS-02"
    verification:
      - kind: unit
        ref: "BirdiTests/ChallengeCoordinatorTests.swift#testFinishingTheChallengeStopsTheRingAndCancelsTheChain"
        status: pass
    human_judgment: true
    rationale: "Fake engine only; no screen is drawn until plan 03-13"
  - id: D2
    description: "Force-quit, background, alert button, permission off"
    requirement: "HS-14"
    verification:
      - kind: unit
        ref: "BirdiTests/ChallengeCoordinatorTests.swift"
        status: pass
    human_judgment: true
    rationale: "The launch order in BirdiApp is not under test; plan 03-18 checks on the phone"
  - id: D3
    description: "Pause while busy, auto-lock"
    requirement: "HS-09"
    verification:
      - kind: unit
        ref: "BirdiTests/ChallengeCoordinatorTests.swift#testProgressCancelsOnlyTheNextBackup"
        status: pass
    human_judgment: true
    rationale: "Cancel-lead probe P5 is not run; AlarmKit timing needs a device"
duration: 52min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 12: Challenge coordinator Summary

**A Heavy Sleeper alarm now ends only through its challenge: every way into Birdi leads to it, progress pauses the next backup, and real alarms get backup chains.**

**No challenge screen is drawn yet (plan 03-13). Do not send this state to a phone:** a Heavy Sleeper alarm shows Slide to Wake that does nothing, and the challenge route shows no view.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Ring to quiet | aee300f | 3498c37 |
| 2 Every way in | ab4f94c | 191436e |
| 3 Pause and screen | 39ed02f | 1181497 |

## Verification

- ci-macos 52009415303 (RED 1): 559 app tests, 26 failures.
- ci-macos 52010927179 (GREEN 1, RED 2): failures in the Task 2 tests, plus two test-process crashes (see deviation 1).
- ci-macos 52012771221 (GREEN 2, RED 3): 582 app tests, 10 failures, all Task 3, no crash.
- ci-macos 52013998942 (final): 582 app, 460 BirdiCore, 30 BirdiShared tests, 0 failures.
- ci-linux 52013998984 (same snapshot): passed.
- `scripts/check_guards.sh`: guards OK.

## Deviations from Plan

**1. [Rule 1 - Bug] The finishing task freed the data store too early**
- **Found during:** Task 2 run
- **Issue:** the task after finishing held the scheduler but not the services, so the store behind the scheduler's context could be freed before the resync. It crashed the test process twice.
- **Fix:** the task holds the whole graph. Commit 3498c37.

**2. [Rule 1 - Bug] Finishing with unreadable records**
- **Fix:** they are no longer written over with an empty list. No test covers this path. Commit 1181497.

**3. [Choices]** `ringEnded()` is separate from `startChallenge()`, so a ring that ends off screen stops and holds nothing. `silentIDs(in:)` reads the records once per live update. `ChallengeEnvironment.tickSleep` is new.

**4. [Test fix]** `testFinishingCoversEveryAlarmThatHasRung` finishes at 07:05:30, because the fake keeps a due alarm that is not alerting.

## Not used yet

`noteProgress()`, `switchToTap(_:)` and `isLocked(alarmID:)` have no caller in the app (screens and lock come in later plans).

## Self-Check: PASSED

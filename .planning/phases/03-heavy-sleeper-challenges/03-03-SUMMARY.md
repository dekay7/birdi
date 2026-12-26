---
phase: 03-heavy-sleeper-challenges
plan: 03
subsystem: core
tags: [swift, birdicore, shake, mantra, tap]
requires: []
provides:
  - "ShakeDetector"
  - "MantraMatcher, MantraAttemptTracker, MantraCounter"
  - "TapPosition, TapChallenge"
affects: [heavy-sleeper-challenges]
actuals:
  tokens: 6994
  tasks: 3
  commits: 5
commits: 5
plan_head_before: f55fecc8626ba46944a28e76d9691248bbd83319
plan_head_after: a104a3a5793cbf88b2835f1d9a8c0c60774c649a
tech-stack:
  added: []
  patterns: ["Detectors are pure values fed by the caller; no clock or hardware"]
key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/ShakeDetector.swift
    - Packages/BirdiCore/Sources/BirdiCore/MantraMatcher.swift
    - Packages/BirdiCore/Sources/BirdiCore/TapChallenge.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ShakeDetectorTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/MantraMatcherTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/TapChallengeTests.swift
  modified: []
key-decisions:
  - "03-03: an attempt consumes the fullest stretch of the phrase, so one saying with words before it counts once"
  - "03-03: the first moving Tap position is chosen so that a 120 point jump from it is possible"
requirements-completed: [HS-03, HS-04, HS-05]
coverage:
  - id: D1
    description: "Shake counting from raw samples"
    requirement: "HS-03"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ShakeDetectorTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "Phrase matching, attempts and repeat counting"
    requirement: "HS-05"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/MantraMatcherTests.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "Moving button positions stay inside the field and jump"
    requirement: "HS-04"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/TapChallengeTests.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "Shake numbers feel right on a phone"
    requirement: "HS-03"
    verification: []
    human_judgment: true
    rationale: "Starting values; tuned on the phone in plan 03-18"
duration: 13min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 03: Shake, mantra and tap detectors Summary

**Shakes, phrase repeats and moving button positions are decided by pure BirdiCore values with Linux tests.**

`requirements-completed` copies the plan's list as the template requires. The app UI and sensors come in later plans.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Shake detector | 91174c4 | 70a3993 |
| 2 Mantra matcher | (with GREEN) | b004d3e |
| 3 Tap positions | b4e6272 | a104a3a |

## Verification

- ci-linux RED runs: 51976275390 (363 tests), 51976642645 (378, 13 issues), 51977147420 (386). All passed `check tdd-red-evidence`. Run 51976089685 failed to compile (test error, fixed) and is not evidence.
- ci-linux GREEN runs: 51976451061 (363), 51976919972 (379), 51977336344 (386). All passed.
- `scripts/check_guards.sh`: guards OK.

## Deviations from Plan

**1. [Rule 1 - Bug] One saying could count as two attempts**
- **Found during:** Task 2
- **Issue:** taking the shortest window as the plan describes leaves the rest of the phrase, which can qualify again, mostly for phrases without common words or with words said before them.
- **Fix:** `attempts` consumes the fullest stretch of the phrase. `MantraCounter` uses the shortest window, as planned. Two extra tests.
- **Commit:** b004d3e

**2. [Rule 1 - Bug] A first button position in the middle of a small field blocks the next jump**
- **Found during:** Task 3
- **Fix:** the first position must have a corner at least 120 points away.
- **Commit:** a104a3a

Process: Task 2 has no separate RED commit.

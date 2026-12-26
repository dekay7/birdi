---
phase: 03-heavy-sleeper-challenges
plan: 11
subsystem: editor
tags: [swift, swiftui, heavy-sleeper, permissions, speech]
requires:
  - phase: 03-06
    provides: "ChallengePermissionReading, ShakeSampling"
  - phase: 03-07
    provides: "SpeechModelProviding, MantraListening"
  - phase: 03-08
    provides: "CameraProviding, PhotoClassifying"
provides:
  - "ChallengeEnvironment and AppServices.challengeEnvironment (the speech model is now in the services graph)"
  - "HeavySleeperEditorModel and its Notice"
  - "HeavySleeperSection, PhotoObjectList"
affects: [challenge-coordinator, challenge-screens]
actuals:
  tokens: 8797
  tasks: 3
  commits: 6
commits: 6
plan_head_before: c3da851d20a036b75c7ccae8974a2f30e20e3869
plan_head_after: 3ddc11e0c93b11805aa8e49015be89f805efb592
tech-stack:
  added: []
  patterns: ["onChange and task sit on single rows, because on a Section they run once per row"]
key-files:
  created:
    - Birdi/Services/Challenges/ChallengeEnvironment.swift
    - Birdi/Services/Challenges/HeavySleeperEditorModel.swift
    - Birdi/Views/Editor/HeavySleeperSection.swift
    - Birdi/Views/Editor/PhotoObjectList.swift
    - BirdiTests/HeavySleeperEditorTests.swift
  modified:
    - Birdi/App/AppServices.swift
    - Birdi/Views/Editor/AlarmEditorView.swift
key-decisions:
  - "03-11: opening a saved Mantra alarm with microphone access downloads a missing speech model"
requirements-completed: [HS-01, HS-05, HS-07, HS-11]
coverage:
  - id: D1
    description: "Editor section, rows per challenge, stored values, phrase and object rules"
    requirement: "HS-01"
    verification:
      - kind: unit
        ref: "BirdiTests/HeavySleeperEditorTests.swift"
        status: pass
    human_judgment: true
    rationale: "The views are not rendered in tests; plan 03-18 looks at them on the phone"
  - id: D2
    description: "Access prompts, refusals, late answers, speech download states"
    requirement: "HS-05"
    verification:
      - kind: unit
        ref: "BirdiTests/HeavySleeperEditorTests.swift#testALateAnswerDoesNotChangeAnotherChallenge"
        status: pass
    human_judgment: true
    rationale: "Fake permissions and speech model; the real prompts and download need a device"
duration: 47min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 11: Heavy Sleeper editor Summary

**Every Heavy Sleeper setting can be made in the Alarm Editor, access is asked for when the challenge is chosen, and the speech model is downloaded then.**

This also closes the 03-07 note: the speech model is now one object in `AppServices.challengeEnvironment`.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Section | feb1339 | 57185d8 |
| 2 Permissions and download | 6496457 | 3d59ed2 |
| 3 Phrase, objects, picker | 72e3ff3 | 3ddc11e |

## Verification

- ci-macos 52003932752 (RED 1): 537 app tests, 7 failures.
- ci-macos 52005312121 (GREEN 1, RED 2): 546 app tests, 19 failures, all Task 2.
- ci-macos 52006935386 (GREEN 2, RED 3): 551 app tests, 7 failures, all Task 3.
- ci-macos 52008163617 (final): 551 app, 460 BirdiCore, 30 BirdiShared tests, 0 failures.
- ci-linux 52008163546 (same snapshot): passed.
- `scripts/check_guards.sh`: guards OK.

## Deviations from Plan

**1. [Choice]** `HeavySleeperEditorModel.notice` is computed, so the download progress follows the model. It also remembers when the model itself moved the picker to Tap, so the change event that causes does not clear the notice.

**2. [Choice]** `testTurningThePhotoPickerOffAsksForTheCamera` passed already in RED 3, because Task 2 built `photoPickerChanged`.

## Next

Between this plan and 03-13 Heavy Sleeper can be switched on without a challenge screen. No build should go to the phone in that time.

## Self-Check: PASSED

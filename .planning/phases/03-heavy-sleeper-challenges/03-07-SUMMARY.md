---
phase: 03-heavy-sleeper-challenges
plan: 07
subsystem: ios
tags: [swift, speech, speechanalyzer, avaudioengine, guards, xctest]
requires:
  - phase: 03-02
    provides: "HeavySleeperConfig.defaultPhrase"
  - phase: 03-03
    provides: "MantraCounter"
provides:
  - "MantraListening with SpeechMantraListener and FakeMantraListener"
  - "SpeechModelProviding with SpeechModel and FakeSpeechModel, SpeechModel.locale(for:)"
  - "Guard 14 allows MantraListener.swift under the same Bluetooth and mixing rules"
affects: [challenge-coordinator, heavy-sleeper-editor]
actuals:
  tokens: 8270
  tasks: 2
  commits: 5
commits: 5
plan_head_before: 24020247c3c122a1e807895287703931297f4893
plan_head_after: 0db40f237218064f332949bef5c911baacd0ed4d
tech-stack:
  added: []
  patterns: ["The Speech framework calls are injected closures (SpeechSystem)"]
key-files:
  created:
    - Birdi/Services/Challenges/MantraListener.swift
    - Birdi/Services/Challenges/SpeechModel.swift
    - BirdiTests/MantraListenerTests.swift
  modified:
    - Birdi/Services/AudioEngine.swift
    - scripts/check_guards.sh
key-decisions:
  - "03-07: a failed speech download stays failed across refreshes until an install succeeds"
requirements-completed: [HS-05]
coverage:
  - id: D1
    description: "Finalized text from the microphone, and the listener's failure and interruption states"
    requirement: "HS-05"
    verification:
      - kind: unit
        ref: "BirdiTests/MantraListenerTests.swift#testTheRealListenerWithoutAccessReportsFailed"
        status: pass
    human_judgment: true
    rationale: "No microphone or speech model in the simulator; plan 03-18 checks on the phone"
  - id: D2
    description: "Readiness state and download"
    requirement: "HS-05"
    verification:
      - kind: unit
        ref: "BirdiTests/MantraListenerTests.swift#testRefreshNeverStartsADownload"
        status: pass
    human_judgment: false
duration: 35min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 07: Mantra listener and speech model Summary

**Birdi can turn speech into finalized text on the device and can tell beforehand whether that will work.**

## Permission finding for HS-05

Birdi asks for microphone access only. The code never calls `SFSpeechRecognizer.requestAuthorization`, which belongs to the older recognizer. `NSSpeechRecognitionUsageDescription` is present (plan 03-06). Whether iOS still shows a speech prompt is checked on the phone in plan 03-18.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Listener | 91745ed | d01712b |
| 2 Speech model | 71be738 | 1389cf1 |

0db40f2 moved the speech model tests into `MantraListenerTests.swift`, where the plan's acceptance check looks for them.

## Verification

- ci-macos 51988082306 (RED 1): 466 app tests, 9 failures.
- ci-macos 51989443388 (GREEN 1 and RED 2): 475 app tests, 39 failures, all in the speech model tests.
- ci-macos 51990814346 (GREEN 2): 475 app, 434 BirdiCore, 30 BirdiShared tests, 0 failures.
- ci-macos 51992005050 (the 03-08 RED run) verified the test move 0db40f2: the speech model tests pass, and all 8 failures of 482 are in PhotoClassifierTests.
- `scripts/check_guards.sh`: guards OK.

Guard 14 on a copy of the tree:

```
copy, unchanged                      guards OK
AVAudioSession in a third file       GUARD FAILED: audio-stays-in-bedside: Birdi/Services/Third.swift:1
allowBluetooth in MantraListener     GUARD FAILED: audio-stays-in-bedside: Birdi/Services/Challenges/MantraListener.swift:256
```

Run 51989404535 was cancelled: a refused file write meant its tree could not compile.

## Deviations from Plan

**1. [Choice]** `SpeechSystem` (injected Speech framework calls) is not named in the plan. It is what lets the real `SpeechModel` be tested.

The object is not in the services graph yet; the plan's file list does not include it, so a later plan has to add it.

## Self-Check: PASSED

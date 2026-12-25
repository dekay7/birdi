---
phase: 02-sunrise-engine-audio
plan: 15
subsystem: ios
tags: [swift, avfoundation, avaudiosession, callkit, xctest, gap-closure]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "Pre-alarm audio controller and guard 14 (02-09); call state seam and suspend rule (02-12)"
provides:
  - "AudioPlaying.sharesWithCall: a .playback session with .mixWithOthers during a call, with no speaker override"
  - "AudioPlaying.hold() and PreAlarmAudioController.hold(), called from BedsideSession.suspend()"
  - "A limit of three interruptions per call (PreAlarmAudioController.maxCallInterruptions)"
  - "Guard 14 allows mixing only on a line that sets the .playback category"
  - "AUD-02, AUD-03, D-16, roadmap criterion 2 and UAT test 19 reworded; WR-08 fixed"
affects: [bedside-mode, phase-02-verification, phase-02-uat]

# Actuals (#2632): chars/4 over the realized diff
actuals:
  tokens: 5018
  tasks: 3
  commits: 5

commits: 5
plan_head_before: 53baa4a1a4fcfdd1b8fe807dae1a209caa149593
plan_head_after: 785a2f8e12e29025165f88bc21e25014475ad5d1

tech-stack:
  added: []
  patterns:
    - "One audio session setup for normal use and a second one while a call is active, chosen at each prepare and play"

key-files:
  created: []
  modified:
    - Birdi/Services/AudioEngine.swift
    - Birdi/Services/BedsideSession.swift
    - BirdiTests/AudioEngineTests.swift
    - scripts/check_guards.sh
    - .planning/REQUIREMENTS.md
    - .planning/ROADMAP.md
    - .planning/phases/02-sunrise-engine-audio/02-CONTEXT.md
    - .planning/phases/02-sunrise-engine-audio/02-UAT.md
    - .planning/phases/02-sunrise-engine-audio/02-REVIEW-DISPOSITION.md

key-decisions:
  - "02-15: during a call the pre-alarm sound uses .playback with .mixWithOthers and no speaker override; if iOS refuses, it pauses and resumes as before (D-16 amended 2026-12-24)"
  - "02-15: Birdi holds the sound when it is suspended and gives the audio session back; after three interruptions in one call it waits for the call to end"

patterns-established:
  - "Each setCategory call stays on one line, because guard 14 reads lines"

requirements-completed: [AUD-01, AUD-02, AUD-03]

coverage:
  - id: D1
    description: "A sound that a call interrupted starts again during the call in the shared session, also when the window opens during a call and in Bedside Mode"
    requirement: "AUD-03"
    verification:
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testTheSoundComesBackDuringACall"
        status: pass
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testASoundThatStartsDuringACallSharesFromTheStart"
        status: pass
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testACallWithBedsideModeOpenKeepsTheSoundPlaying"
        status: pass
    human_judgment: false
  - id: D2
    description: "A refusal pauses the sound and it resumes after the call; a call that ends moves the sound out of the shared session"
    requirement: "AUD-03"
    verification:
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testACallTheSystemGivesNoRoomToStillPausesAndResumesTheSound"
        status: pass
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testWhenTheCallEndsTheSoundLeavesTheSharedSession"
        status: pass
    human_judgment: false
  - id: D3
    description: "During a call the sound stops at another alarm's ring, and fades and stops at this session's alarm time"
    requirement: "AUD-03"
    verification:
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testAnAlarmRingingDuringACallStopsTheSoundAtOnce"
        status: pass
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testDuringACallTheSoundFadesAndStopsAtTheAlarmTime"
        status: pass
    human_judgment: false
  - id: D4
    description: "Leaving Birdi during a call holds the sound, and returning before the alarm time starts it again (WR-08)"
    requirement: "AUD-01"
    verification:
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testLeavingBirdiDuringACallHoldsTheSoundAndReturningStartsItAgain"
        status: pass
    human_judgment: false
  - id: D5
    description: "After three interruptions in one call the sound waits for the call to end"
    requirement: "AUD-03"
    verification:
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift#testAfterThreeInterruptionsInOneCallTheSoundWaitsForTheCallToEnd"
        status: pass
    human_judgment: false
  - id: D6
    description: "Guard 14 allows the mixing option only with the .playback category and still rejects Bluetooth options"
    verification:
      - kind: other
        ref: "bash scripts/check_guards.sh, plus two temporary edits of AudioEngine.swift that it rejected"
        status: pass
    human_judgment: false
  - id: D7
    description: "On a phone the sound is heard during a call, the call stays clear on its output, and after the call the sound is back on the speaker"
    requirement: "AUD-02"
    verification: []
    human_judgment: true
    rationale: "SystemAudioPlayer has no automated test, and Apple's documentation does not say what either person hears (G-02-19)."

duration: 47min
completed: 2026-12-25
status: complete
---

# Phase 2 Plan 15: Pre-Alarm Sound During a Call Summary

**During a phone call the pre-alarm sound now starts again in a session that mixes with the call, and pauses as before if iOS refuses. The rules pass on the fake player; nobody has heard it on a phone yet.**

## Performance

- **Duration:** about 47 min, mostly waiting for CI
- **Started:** 2026-12-25T00:46:31Z
- **Completed:** 2026-12-25T01:33:45Z
- **Tasks:** 3
- **Files modified:** 9

## Accomplishments

- While a call is active the player uses `.playback` with `.mixWithOthers` and leaves the output alone. Otherwise it uses `.playAndRecord` with `.defaultToSpeaker`, as before.
- A playing sound moves to the matching session, with a fresh soft start, when a call begins or ends.
- The sound is held when Birdi is suspended and starts again on return (WR-08).
- After three interruptions in one call the sound waits for the call to end.
- AUD-02, AUD-03, D-16, the roadmap and UAT test 19 state the new rule.

## Task Commits

1. **Task 1 (RED): tests for the sound during a call** - `e040207` (test)
2. **Task 1 (GREEN): the shared session and guard 14** - `7dc2776` (feat)
3. **Task 2 (RED): tests for hold and repeated interruptions** - `516d115` (test)
4. **Task 2 (GREEN): hold on suspend and the limit** - `3f280f2` (fix)
5. **Task 3: requirement, roadmap, D-16, UAT test 19, WR-08** - `785a2f8` (docs)

## CI Evidence

All runs are `ci-macos.yml`.

| Run | Tree | Result |
|-----|------|--------|
| 51696542104 | Task 1 RED (`e040207`) | Compiled; 433 tests, 7 failures, all in the five new tests. Each test failed on a sharing assertion; the call-over test also failed two checks that follow from the missing restart |
| 51697564739 | `7dc2776` | success |
| 51698497329 | `7dc2776`, tracer re-check | success |
| 51699851299 | Task 2 RED (`516d115`) | 437 tests, 7 failures: 3 in the hold test and 4 in the three-interruption test |
| 51701342691 | `3f280f2` | success; 437 tests, 0 failures |

- The two ring tests (`testAnAlarmRingingDuringACallStopsTheSoundAtOnce`, `testDuringACallTheSoundFadesAndStopsAtTheAlarmTime`) passed at once in run 51699851299, as the plan allowed. Birdi's own stop already covered both.
- Guard trial: with `.mixWithOthers` added to the `.playAndRecord` line in the working tree, `bash scripts/check_guards.sh` failed with `audio-stays-in-bedside: Birdi/Services/AudioEngine.swift:129`. A second trial with `.allowBluetooth` also failed. Both edits were undone and the guards then printed `guards OK`.
- No existing test changed. Only the two test rigs and `makeController` gained a `FakeCalls`.
- RED evidence was assessed by reading the failing assertions. `gsd_run check tdd-red-evidence` was not run: `tdd_mode` is off and the classifier has no adapter for XCTest console output.

## Decisions Made

None beyond the plan and the user's decision of 2026-12-24 recorded in it.

## Deviations from Plan

- AUD-03, D-16 and the roadmap say the sound never plays over a ringing **Birdi** alarm, where the plan's Task 3 text said "a ringing alarm". During a call an alarm from another app does not stop the sound, so the wider wording would not be true.
- As in 02-13 and 02-14, the GREEN edits of Tasks 1 and 2 were written while their RED runs were going, and were committed only after those runs had failed as expected.

## Known Limits

- The sound may come back while the phone is still ringing, because a ringing call counts as active.
- During a call, an alarm from another app does not stop the sound.
- `SystemAudioPlayer` (the category switch, the skipped speaker override and the session release in `hold()`) is only compiled in CI. No test runs it.
- If the device check goes badly, remove the `isCallActive` argument in `BedsideSession.startAudio`: the sound then pauses and resumes as before.

## Open Items for Verification

- **G-02-19 stays open.** It closes after the first device check below, or once the user accepts the fallback.
- **UAT test 19** now expects the sound during a call, but still reads `result: pass` with the note from the earlier build, where the sound did not play. The plan said to leave results alone.
- AUD-02 and AUD-03 were already checked off in REQUIREMENTS.md and stay so, although their new text is not yet proven on a phone.
- D-15 in 02-CONTEXT.md still names a `.playback` session. This predates this plan and AUD-02 has the current rule.

## Device Checks Still Open

Not blocking, on a TestFlight build, with the full steps in the plan's `<human-check>` blocks:

1. With a helper calling: is the sound back within about 5 seconds, can you hear it, earpiece or speaker, is the call clear, and does the helper hear it? Once with FaceTime too.
2. Stay on a call until the alarm rings: the sound stops within about a second and Slide to Wake works.
3. Go to the Home Screen during a call, return and hang up: no sound on the Home Screen, back with Birdi, speaker after the call.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- This was the last plan of Phase 2. The phase verifier and the device checks are next.

---
*Phase: 02-sunrise-engine-audio*
*Completed: 2026-12-25*

## Self-Check: PASSED

The five task commits are ancestors of HEAD and the listed source files exist.

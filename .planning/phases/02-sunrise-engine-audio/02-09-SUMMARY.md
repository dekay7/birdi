---
phase: 02-sunrise-engine-audio
plan: 09
subsystem: audio-engine
tags: [avaudiosession, avaudioplayer, playandrecord, speaker-routing, interruptions, bedside-mode, xctest, swift-testing, guards]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideSession and coordinator (02-01), RingTracker and handleLive (02-05), five .m4a loops in the bundle (02-06), WakeWindow, SunriseCurve.eased and the tick loop (02-07), Active Alarm route (02-08)"
provides:
  - "BirdiCore AudioLevel.volume(at:window:maxVolume:playbackStartedAt:), fadeOutSeconds, softStartSeconds, lowVolumeThreshold"
  - "BirdiCore AudioPortKind, AudioRoutePolicy.shouldOverrideToSpeaker, AudioResumePolicy.shouldResume"
  - "SoundCatalog.loopFileName(for:)"
  - "Birdi/Services/AudioEngine.swift: AudioInterruption, AudioPlaying, SystemAudioPlayer, FakeAudio, PreAlarmAudioController"
  - "BedsideEnvironment.makeAudioPlayer; BedsideSession.stopAudio, restartAudio, suspend, resume, isSuspended, isAudioInterrupted"
  - "NSMicrophoneUsageDescription; guard 14 audio-stays-in-bedside; AUD-02 wording"
affects: [02-10-bedside-exits, phase-03-heavy-sleeper]

requirements-completed: [AUD-01, AUD-02, AUD-03]

actuals:
  tokens: 16396
  tasks: 3
  commits: 6

commits: 6
plan_head_before: 1ca0a7cad2d572bbab482651f3726f59f90ee8bc
plan_head_after: d7eb47925e49e3f5a7fa18745ea709224627dce2

tech-stack:
  added: []
  patterns:
    - "All playback and session code sits in one file behind AudioPlaying; the default BedsideEnvironment player is FakeAudio, only live() makes a real one"
    - "The audio controller reads no clock: every update and interruption notice is told the time"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/AudioLevel.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/AudioLevelTests.swift
    - Birdi/Services/AudioEngine.swift
    - BirdiTests/AudioEngineTests.swift
  modified:
    - Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift
    - Birdi/Services/BedsideSession.swift
    - Birdi/Services/BedsideCoordinator.swift
    - project.yml
    - scripts/check_guards.sh
    - .planning/REQUIREMENTS.md

key-decisions:
  - "The tick loop lands a tick on the alarm time and the player ramps to silence itself (AudioPlaying.fadeOut); one second ticks alone gave no audible fade"
  - "A ring from another alarm stops the pre-alarm sound, and the sound returns once that ring is over; a ring from the Bedside alarm ends the session as before"
  - "USB-C earphones (.usbAudio) count as wired headphones"
  - "A start the system refuses (window opening during a call) counts as an interruption and is retried every 5 seconds"

patterns-established:
  - "BedsideSession.suspend and resume give the screen back and take it again through the same two helpers enter and exit use"

coverage:
  - id: D1
    description: "Pre-alarm level: silent before the window, the sunrise's eased curve to the maximum at the alarm time, 3 s soft start, 1 s fade, clamped maximum"
    requirement: AUD-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/AudioLevelTests.swift (swift-test-core 311 passed)"
        status: pass
    human_judgment: false
  - id: D2
    description: "The Bedside session plays the alarm's bundled loop on that level, creates no player when no sound is chosen, fades at the alarm time and stops on exit"
    requirement: AUD-01
    verification:
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift (27 tests, CI run 51043975114)"
        status: pass
    human_judgment: false
  - id: D3
    description: "A call pauses the sound, it resumes only before the alarm time (with the 5 s retry), and Bedside Mode survives the call going to the background"
    requirement: AUD-03
    verification:
      - kind: unit
        ref: "BirdiTests/AudioEngineTests.swift (controller, suspend and coordinator tests, CI run 51043975114)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Speaker unless wired headphones are connected (the rule; the real routing runs only on a phone)"
    requirement: AUD-02
    verification:
      - kind: unit
        ref: "AudioPolicyTests in AudioLevelTests.swift"
        status: pass
    human_judgment: false
  - id: D5
    description: "Playback stays inside Bedside Mode: only AudioEngine.swift touches playback, no Bluetooth or mixing option, no audio background mode"
    requirement: AUD-01
    verification:
      - kind: other
        ref: "scripts/check_guards.sh guard 14; four temporary mutations each made it fail"
        status: pass
    human_judgment: false
  - id: D6
    description: "On a real phone: the sound rises with the light, goes quiet as the alarm tone starts, plays from the speaker with idle earbuds, pauses and returns around a call, and shows no microphone prompt or orange dot"
    requirement: AUD-02
    verification: []
    human_judgment: true
    rationale: "CI runs only FakeAudio. SystemAudioPlayer is compiled but has never played, and routing, interruptions and prompts exist only on a device."

duration: 30min
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 09: Pre-alarm Audio Summary

**In Bedside Mode the alarm's chosen loop now rises from silence with the sunrise to its maximum at the alarm time, fades out over one second or stops when an alarm rings, is forced to the speaker unless wired headphones are in, and pauses for a phone call. All of this is tested on a fake player; none of it has been heard on a phone yet.**

## Performance

- **Duration:** about 30 min (started 10:58 UTC), most of it waiting on three macOS CI runs
- **Tasks:** 3 of 3
- **Files:** 11 (4 created, 7 modified), 1330 insertions and 29 deletions
- **Commits:** 6 (`git rev-list --count 1ca0a7c..d7eb479`)

## Accomplishments

- **Tracer (Task 1):** `AudioLevel` and `SoundCatalog.loopFileName(for:)` in BirdiCore; `AudioEngine.swift` with the `.playAndRecord` and `.defaultToSpeaker` session, one looping `AVAudioPlayer`, `FakeAudio` and `PreAlarmAudioController`; the Bedside session owns one controller per run.
- **Calls, routing and rings (Task 2):** speaker override after activation and every route change; legacy interruption notification plus a 5 second retry; `suspend()` and `resume()` for a call that takes Birdi to the background; a ring silences the sound at once; `NSMicrophoneUsageDescription` added.
- **Guard and wording (Task 3):** guard 14 `audio-stays-in-bedside`; AUD-02 now names `.playAndRecord` with `.defaultToSpeaker`.

## Task Commits

1. **Task 1, RED:** `24c2033` test(02-09)
2. **Task 1, GREEN:** `945a6e5` feat(02-09)
3. **Task 2, tests:** `42cbdb7` test(02-09)
4. **Task 2, GREEN:** `a4105c9` feat(02-09)
5. **Task 3, guard:** `04c9a66` feat(02-09)
6. **Task 3, requirement:** `d7eb479` docs(02-09)

## TDD Gate Compliance

- **Task 1 BirdiCore RED (valid):** `24c2033` has the tests and placeholders. `swift-test-core.sh --filter "AudioLevel|SoundCatalog"` exited 1 (23 tests, 7 failing); `gsd_run check tdd-red-evidence` returned `RED_EVIDENCE_OK` for `loopFileNameComesFromTheManifest` (expected `gentle_birds.m4a`, got nil) and `reachesTheMaximumExactlyAtTheAlarmTime` (expected 0.4, got 0.0). Both failed on the planned assertion because the behavior was missing.
- **Task 2 BirdiCore tests passed at once:** the plan had Task 1 add `AudioRoutePolicy` and `AudioResumePolicy`, so their tests in `42cbdb7` never failed.
- **App tests RED not machine-validated:** app code compiles only on macOS CI and the RED commits name members that did not exist yet, so a RED run would only have been a compile failure.
- No REFACTOR commit.

## Tracer Gate

After the Task 1 code, `swift-test-core.sh` (308 tests) and `ci-verify.sh ci-macos.yml` (run 51040611625, 13 of 13 audio tests) passed before Task 2 started. The tracer's `<human-check>` is marked non-blocking by the plan, `human_verify_mode` is the default `end-of-phase` and there is no `blocking-human` gate, so no checkpoint was raised. The device check is listed below.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] No audible fade with one second ticks**
- **Found during:** Task 1
- **Issue:** at most one tick falls inside the one second fade, and it could land anywhere in that second, so the sound would jump to near silence instead of fading.
- **Fix:** the tick loop waits less than a second when the alarm time is closer, and the controller calls a new `AudioPlaying.fadeOut(over:)` (`AVAudioPlayer.setVolume(_:fadeDuration:)`).
- **Commit:** `945a6e5`

**2. [Rule 1 - Bug] Jump in volume at the alarm time after a very late start**
- **Issue:** fading from the maximum would make a sound still in its soft start get louder at the alarm time.
- **Fix:** the fade starts from the level reached at the alarm time.
- **Commit:** `945a6e5`

**3. [Rule 1 - Bug] Another alarm's ring would end the pre-alarm sound for the whole session**
- **Issue:** `stopAudio()` on any ring stops the controller for good, so an unrelated ring hours earlier would leave the wake window silent. A Bedside Mode started under a ringing alarm would also have played over its tone.
- **Fix:** `restartAudio()` when a non-target ring ends and nothing else rings; `start` silences the session when a ring is already showing.
- **Commit:** `a4105c9`

**4. [Rule 2 - Missing] Small additions in the audio path**
- USB-C earphones report as `.usbAudio` and are mapped to wired headphones (D-15).
- Birdi's own route override is ignored in the route change handler, which would otherwise loop.
- A refused start is retried like an interruption.
- A maximum volume outside 0 to 1 is clamped.
- Guard 14 also catches `audio` in the list form of `UIBackgroundModes`.
- **Commits:** `945a6e5`, `a4105c9`, `04c9a66`

**5. [Rule 3 - Blocking] Test file did not compile**
- **Issue:** CI run 51042991273 failed: two nested test rigs needed `@MainActor`.
- **Fix:** added; run 51043975114 passed (392 app tests).
- **Commit:** `a4105c9`

**Total deviations:** 5 auto-fixed. **Impact:** `AudioPlaying` gained `fadeOut(over:)` and `BedsideSession` gained `restartAudio()` beyond the plan's interface list.

## Known Limitations

- **A call outside the sound's window still ends Bedside Mode if it takes Birdi to the background.** iOS reports interruptions only to an app with an active audio session, which exists only from the window start. The same applies to an alarm with no pre-alarm sound, inside the window too. The plan's design (suspend only while the audio is interrupted) has this gap; closing it needs another call signal such as CallKit, which was not added. Worth deciding before the phase is closed.
- The session does not mix, so music or a podcast from another app stops when the window opens.
- Loop loudness is uneven and not compensated: `morning_forest` is about 4.5 dB quieter than the others and some loops peak near 0 dBFS (02-06-SUMMARY.md).
- Locking the phone with the side button still ends Bedside Mode's sound and screen (no audio background mode, accepted earlier).

## Known Stubs

None.

## Threat Flags

None beyond the plan's register. T-02-22: fade and ring stop are tested on the fake. T-02-23: no input node is used; the prompt check is on the device list. T-02-24: speaker override plus guard 14. T-02-25: only `outputVolume` is read.

## User Setup Required

None.

## On-device checks still to do (end of phase, non-blocking)

1. Bedside Mode on a 10 minute sunrise alarm with Gentle Birds: the sound rises from silence with the light and goes quiet in about a second as the alarm tone starts.
2. Note whether iOS showed a microphone prompt or an orange dot. If it did, the user-approved fallback (`.playback` plus a Bluetooth warning) needs planning.
3. With Bluetooth earbuds paired but in their case, the sound plays from the phone speaker. With wired or USB-C earphones, it plays in them; pull them out and it moves to the speaker.
4. Call the phone during the window: the sound pauses; hang up before the alarm time and it returns softly.
5. Listen to each loop at the alarm's maximum, mainly `morning_forest` (quiet) and the loud-peaking ones.

## Next Phase Readiness

Ready for 02-10. `AudioLevel.lowVolumeThreshold` and `AudioPlaying.outputVolume()` are there for the low volume warning; a player made through `BedsideEnvironment.makeAudioPlayer` can read it before the window. 02-10's low battery and alarm-changed exits also need to work on a suspended session (`exit` leaves the brightness alone there) and should be aware that `isSuspended` stops ticks.

## Self-Check: PASSED

The four created files exist; all 6 commits are ancestors of HEAD; `check_guards.sh` prints `guards OK`; `swift-test-core.sh` passed 311 tests; `check_sounds.py` OK; `ci-verify.sh ci-macos.yml` succeeded on the final code (run 51043975114). Acceptance greps: `playAndRecord` 2, `defaultToSpeaker` 2, `func loopFileName` 1, `@Test` in SoundCatalogTests 16 and AudioLevelTests 10, `overrideOutputAudioPort` 1, `interruptionNotification` 1, `func suspend` 1, `NSMicrophoneUsageDescription` 1, `func test` in AudioEngineTests 27, `audio-stays-in-bedside` 2, `playAndRecord` in REQUIREMENTS 1.

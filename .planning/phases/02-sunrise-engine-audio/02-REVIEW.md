---
phase: 02-sunrise-engine-audio
reviewed: 2026-12-22T19:13:06Z
depth: standard
files_reviewed: 7
files_reviewed_list:
  - Birdi/App/BirdiApp.swift
  - Birdi/Services/BedsideCoordinator.swift
  - Birdi/Services/BedsideSession.swift
  - Birdi/Services/CallObserver.swift
  - Birdi/Services/ScreenControlling.swift
  - BirdiTests/AudioEngineTests.swift
  - BirdiTests/BedsideCoordinatorTests.swift
findings:
  critical: 0
  warning: 8
  info: 4
  total: 12
  necessity: 0
status: issues_found
---

# Phase 2: Code Review Report

**Reviewed:** 2026-12-22T19:13:06Z
**Depth:** standard
**Files Reviewed:** 7
**Status:** issues_found

## Summary

This review covers the gap closure changes since `944fae53` (plans 02-11 and 02-12). CR-01 is fixed in the code. No new critical issue was found. There is one new warning (WR-08): the new call rule can suspend a session whose sound is still playing, and nothing then restarts that sound if iOS stops it silently.

WR-01 to WR-07 and IN-01 to IN-04 are all still open.

| Earlier finding | State after these commits |
|---|---|
| CR-01 brightness lost off the foreground | Fixed. Device check still needed |
| WR-01 | Open. The `.background` branch changed, the no-session case did not |
| WR-02, WR-03, WR-04 | Open. Line numbers moved |
| WR-05, WR-06, WR-07 | Open. Cited code not changed |
| IN-01 | Open. WR-08 adds a second way to reach it |
| IN-02, IN-03, IN-04 | Open. Cited code not changed |

**How CR-01 was fixed:**

- `UIKitScreen` keeps the screen it captured and writes to it off the foreground.
- `restoreScreen()` and `recoverSavedBrightness` remove the saved value only after a foreground write.
- `takeScreen()` prefers a saved value over the current reading, so resume no longer saves the dimmed level.
- `FakeScreen` now drops off-foreground writes, and tests cover the background, inactive-stop and suspend/resume paths.

If iOS drops the background write, the screen stays dim until Birdi is opened again. A stale saved value can also override a brightness chosen in between. Both are the accepted D-23 trade-off and are not listed as findings.

**Scope and limits:**

- The seven files above were reviewed. Carried findings in other files were checked at their cited lines only. The previous report covered 49 files.
- No Swift build or test was run here (no Swift toolchain). `scripts/check_guards.sh` and `scripts/check_sounds.py` pass. The 02-12 summary reports 421 tests with 0 failures in CI; that run was not rechecked.
- `UIKitScreen` and `SystemCallObserver` have no tests and run only on a phone. A device needs to show that iOS accepts a background brightness write, lists a call before Birdi reaches the background, and refuses to start the pre-alarm sound during a call (D-24 now lets Bedside Mode resume while a call is still active).

## Warnings

### WR-01: Backgrounding removes the Active Alarm for a ring that is still sounding, when no Bedside session exists

**File:** `Birdi/Services/BedsideCoordinator.swift:188-194, 228-235`

**Issue:** On `.background` with `session == nil`, `handleScenePhase` calls `exitBedside(.background)`, whose else branch does `setRoute(nil)`. If an alarm is ringing with Birdi open, pressing the lock button or switching apps removes the Active Alarm. `RingTracker` has already reported `.began`, so it does not come back and Slide to Wake is gone for that ring. With a session, the same event keeps the Active Alarm (`sessionEnded` only clears `.bedside`), and the class comment says only a slide, the ring ending or the system removes it. AlarmKit's own stop control still works. In Phase 3 this would let the user skip a challenge.

**Fix:**
```swift
case .background:
    guard let session else { return }  // an Active Alarm stays up while its alarm rings
    if session.isSuspended || session.isAudioInterrupted || environment.calls.hasActiveCall {
        session.suspend()
    } else {
        exitBedside(.background)
    }
```

### WR-02: Slide to Wake on a different alarm ends the Bedside session for the morning alarm

**File:** `Birdi/Services/BedsideCoordinator.swift:347-354`

**Issue:** `slideToWake()` always calls `exitBedside(.slideToWake)` and `setRoute(nil)`. If a 06:00 alarm or a Wake-Up Check follow-up rings while Bedside Mode waits for 07:00, sliding (the only control on screen) ends the session. The later sunrise and sound never happen, and no notice is left. `handleLive` keeps the session when the same other alarm is stopped from AlarmKit's banner, so the two stop paths disagree.

The method also clears the route if a second alarm began ringing during the `await`. `SlideToWake`'s `@State isComplete` would carry over if the route changed from one ringing alarm to another, leaving the second slider dead.

**Fix:**
```swift
await services.engine.stop(id: info.alarmKitID)
if info.alarmKitID == bedsideTargetID { exitBedside(.slideToWake) }
if activeAlarmInfo?.alarmKitID == info.alarmKitID {
    setRoute(session == nil ? nil : .bedside)
}
```
Also add `.id(info.alarmKitID)` to `ActiveAlarmView` in `BedsideCover`, and restart the audio as the `.ended` path does.

### WR-03: The Active Alarm can be shown at brightness 0

**File:** `Birdi/Services/BedsideSession.swift:322-323, 363-373`

**Issue:** The tick loop keeps running under the Active Alarm and writes `targetBrightness` every second while Birdi is in the foreground. That is 0 when screen sunrise is off, when sunrise is off, or when another alarm rings before the window opens. The user then has to find Slide to Wake on a screen at minimum brightness. Taps cannot peek, because the Active Alarm covers the Bedside view.

**Fix:** Give the session an `isRinging` flag, set from the `.began` handling and cleared on `.ended`. While set, `targetBrightness` should return at least the saved brightness:
```swift
if isRinging { return max(rampBrightness, savedBrightness ?? Self.peekBrightness) }
```

### WR-04: Bedside Mode runs for alarms that will not ring, and never ends on its own after the alarm time

**File:** `Birdi/Services/BedsideCoordinator.swift:88-114`, `Birdi/Services/BedsideSession.swift:149-157, 306-348`, `Birdi/Views/Home/NextAlarmCardModel.swift:80`

**Issue:** `canStartBedside` checks only the ring toggle and a denied permission. `start()` checks neither that AlarmKit holds the occurrence nor that `fireDate` is still ahead.

- If scheduling failed (limit reached, engine error, paused scheduler), `wasScheduled` stays false. Bedside Mode runs a convincing sunrise for an alarm that never rings.
- A tap on a card up to 30 seconds stale, or an entry alert confirmed late, starts a session whose time has passed. It goes to full brightness at once.
- In both cases no ring event ends the session. A plugged-in phone stays at the last brightness with auto-lock off indefinitely.

**Fix:** Refuse `start()` when `fireDate <= scheduler.now()` or `scheduledTargetID(...) == nil` (with a short message saying the alarm is not scheduled). In `tick()`, exit with a notice once `now` is well past `fireDate` (for example 30 minutes) with no ring observed.

### WR-05: Removed sounds have no migration, and scheduled alarms still name the deleted tone files

**File:** `Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift:78-82`, `Packages/BirdiCore/Sources/BirdiCore/Resync.swift:125-139`

**Issue:** This phase deletes `bright_birdsong.caf`, `rising_tone.caf` and `light_wind`.

- AlarmKit alarms scheduled by an earlier build keep `.named("rising_tone.caf")`. `resyncPlan` matches on (alarm, fire date, kind), so they are never replaced, for up to 14 days. The Phase 1 spike showed an unresolvable name playing the system default tone. A deleted file probably does the same, but that is not verified.
- Stored alarms keep the removed tone ID. New occurrences use the system sound while the editor picker shows "Rising Tone" as selected.
- A stored `light_wind` gives a silent Bedside Mode until the alarm is saved again. The loop fallback in `validated()` only runs on save.

**Fix:** Add a one-time launch migration that rewrites removed IDs (`crisp_chime`, `gentle_birds`), then cancels and reschedules the affected AlarmKit entries. Storing the tone file name in `ScheduledOccurrence` and including it in the resync diff would cover this and future cases.

Related, from Phase 1: because the diff ignores the tone and label, editing an alarm's tone does not update occurrences already scheduled. Please track this separately; it affects which sound rings.

### WR-06: VoiceOver probably loses Exit and I'm Up once the clock fades

**File:** `Birdi/Views/Bedside/BedsideView.swift:150-161, 196-215`

**Issue:** The "Exit Bedside Mode" and "Show I'm Up" accessibility actions hang on the clock `Text`, which has `.opacity(session.clockOpacity)`. That reaches 0 about 30 seconds into the sunrise, and SwiftUI normally removes fully transparent views from the accessibility tree. The I'm Up button also has `.opacity(0)` until revealed, despite the comment saying it stays in the tree. A VoiceOver user could then neither leave Bedside Mode nor turn the alarm off early. Needs a device check.

**Fix:** Attach the label and actions to the always-present black background container, or floor the accessibility-bearing view at a tiny opacity (`max(session.clockOpacity, 0.011)`).

### WR-07: The Active Alarm cover cannot present while Home has a sheet open

**File:** `Birdi/Views/Bedside/BedsideCover.swift:20`, `Birdi/App/BirdiApp.swift:19-22`

**Issue:** `handleLive` sets the route even when the alarm editor or Settings sheet is open. A root `fullScreenCover` generally cannot present over a sheet shown by a child view, so Slide to Wake is delayed or never appears. `setRoute` still blocks the Wake-Up prompt. The wake-up prompt has a `homeSheetIsOpen` rule for this reason; the Bedside cover has none. A similar race is possible when a follow-up alarm rings while the "Are you up?" cover is being dismissed. AlarmKit's alert still rings and can be stopped. Needs a device check.

**Fix:** Dismiss Home sheets when an Active Alarm route appears (keeping any editor draft), or present the Active Alarm from the topmost presented controller or a separate window.

### WR-08: A suspend for a call leaves the sound controller in the playing state

**File:** `Birdi/Services/BedsideSession.swift:272-285`, `Birdi/Services/BedsideCoordinator.swift:229-232`, `Birdi/Services/AudioEngine.swift:274-284`

**Issue:** Before 02-12, a session was suspended only when its sound was already interrupted. `hasActiveCall` alone now suspends it, including while the loop is playing and no interruption notice has arrived (and may not, for example for a call that is already on hold after the sound resumed). `suspend()` does not touch `audio`. Birdi declares no audio background mode (`project.yml:43`), so iOS stops the sound of a backgrounded app. On return the controller still believes it is playing and `update` only sets the volume. Unless iOS sends an interruption notice, the loop stays silent for the rest of the window.

No test covers this: the `hasActiveCall` tests use an alarm with no sound or a time before the window, and the sound tests emit `.began` first. The failure itself depends on how iOS reports it, so it needs a device check.

**Fix:** Hold the sound in `suspend()` the same way an interruption does, so the resumed tick starts it again:
```swift
func suspend() {
    guard isActive, !isSuspended else { return }
    if let services { audio?.handle(.began, now: services.scheduler.now()) }
    isSuspended = true
    // ... unchanged
}
```
Add a test with `calls.hasActiveCall = true`, a playing loop and no `.began`, asserting that the player is paused on leave and started again on return. The IN-01 fix would also cover the silent case.

## Info

### IN-01: The audio controller does not notice a player that stopped silently

**File:** `Birdi/Services/AudioEngine.swift:274-286`
**Issue:** Once started, `update` only sets the volume. If playback stops without an interruption notice (a media services reset, for one), the loop stays silent for the rest of the window.
**Fix:** In that branch, call `start(now:)` again when `!player.isPlaying`, with the same retry throttle.

### IN-02: `outputVolume()` on `AudioPlaying` is never called

**File:** `Birdi/Services/AudioEngine.swift:31, 98, 216`
**Issue:** The app reads the volume through `BedsideEnvironment.readOutputVolume`. The protocol member and `FakeAudio.outputVolumeValue` are dead.
**Fix:** Remove them.

### IN-03: A failed stop still closes the Active Alarm

**File:** `Birdi/Services/AlarmKitEngine.swift:62-64`
**Issue:** `try?` discards the error and the comment assumes it can only mean "already stopped". If that is wrong, the view closes while the alarm keeps ringing.
**Fix:** Log the error, or return success and close the view only when the stop worked or the alarm is gone.

### IN-04: The sound checker's docstring is stricter than its rule

**File:** `scripts/check_sounds.py:15, 323-349`
**Issue:** The docstring says the library is "exactly five loops and two tones", but `final_library_violations` only checks that those IDs exist. Extra loops or tones pass.
**Fix:** Also report unexpected `loop` and `tone` IDs, or reword the docstring.

---

_Reviewed: 2026-12-22T19:13:06Z_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

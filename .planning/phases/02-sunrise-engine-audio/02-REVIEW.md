---
phase: 02-sunrise-engine-audio
reviewed: 2026-12-22T12:20:00Z
depth: standard
files_reviewed: 49
files_reviewed_list:
  - Birdi/App/AppServices.swift
  - Birdi/App/BirdiApp.swift
  - Birdi/Resources/Sounds/sounds.json
  - Birdi/Services/AlarmEngine.swift
  - Birdi/Services/AlarmKitEngine.swift
  - Birdi/Services/AlarmScheduler.swift
  - Birdi/Services/AudioEngine.swift
  - Birdi/Services/BatteryMonitor.swift
  - Birdi/Services/BedsideCoordinator.swift
  - Birdi/Services/BedsideSession.swift
  - Birdi/Services/ScreenControlling.swift
  - Birdi/Services/SunriseEngine.swift
  - Birdi/Services/WakeUpPromptCoordinator.swift
  - Birdi/Views/Bedside/ActiveAlarmView.swift
  - Birdi/Views/Bedside/BedsideCover.swift
  - Birdi/Views/Bedside/BedsideView.swift
  - Birdi/Views/Bedside/SlideToWake.swift
  - Birdi/Views/Diagnostics/PreviewsAndTestsView.swift
  - Birdi/Views/Editor/SunriseAudioSections.swift
  - Birdi/Views/Home/AlarmsHomeView.swift
  - Birdi/Views/Home/BedsideNoticeView.swift
  - Birdi/Views/Home/NextAlarmCard.swift
  - Birdi/Views/Home/NextAlarmCardModel.swift
  - Birdi/Views/Settings/AcknowledgementsView.swift
  - Birdi/Views/Settings/BedsideSettingsSection.swift
  - Birdi/Views/Settings/SettingsView.swift
  - Packages/BirdiCore/Sources/BirdiCore/ActiveAlarm.swift
  - Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift
  - Packages/BirdiCore/Sources/BirdiCore/AudioLevel.swift
  - Packages/BirdiCore/Sources/BirdiCore/BedsideEntry.swift
  - Packages/BirdiCore/Sources/BirdiCore/BedsideText.swift
  - Packages/BirdiCore/Sources/BirdiCore/ClockDrift.swift
  - Packages/BirdiCore/Sources/BirdiCore/RingTracker.swift
  - Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift
  - Packages/BirdiCore/Sources/BirdiCore/SoundCredits.swift
  - Packages/BirdiCore/Sources/BirdiCore/SunriseCurve.swift
  - Packages/BirdiCore/Sources/BirdiCore/WakeWindow.swift
  - Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift
  - project.yml
  - scripts/check_guards.sh
  - scripts/check_sounds.py
  - scripts/generate_tones.py
  - scripts/make_sounds.py
  - BirdiTests/AppBundleTests.swift
  - BirdiTests/AudioEngineTests.swift
  - BirdiTests/BedsideCoordinatorTests.swift
  - scripts/test_generate_tones.py
  - scripts/test_make_sounds.py
  - Packages/BirdiShared/Tests/BirdiSharedTests/ServiceStubTests.swift
findings:
  critical: 1
  warning: 7
  info: 4
  total: 12
  necessity: 0
status: issues_found
---

# Phase 2: Code Review Report

**Reviewed:** 2026-12-22T12:20:00Z
**Depth:** standard
**Files Reviewed:** 49
**Status:** issues_found

## Summary

The pure logic in BirdiCore (curve, window, volume, ring tracking, battery rule) held up. Nothing found blocks or delays the AlarmKit ring. The defects are in the glue between Bedside Mode and iOS.

The main one (CR-01): the real screen drops brightness writes when no scene is foreground-active, but the session still deletes the saved brightness. The fake screen used by every test accepts those writes, so the tests pass.

Verification limits:

- No Swift build or test was run (no Xcode here). `scripts/check_sounds.py` and `scripts/check_guards.sh` both pass.
- Findings about iOS or SwiftUI runtime behavior say so and need a device check.
- Tests were reviewed selectively. `AudioEngineTests` and `BedsideCoordinatorTests` were read in part. The other Phase 2 test files were only spot-checked or not read, and are not in the file list.

## Critical Issues

### CR-01: Saved brightness is thrown away without being restored when Bedside Mode ends off the foreground

**File:** `Birdi/Services/ScreenControlling.swift:22-35`, `Birdi/Services/BedsideSession.swift:155-177`, `Birdi/Services/BedsideCoordinator.swift:225-233`

**Issue:** `UIKitScreen.screen` is nil unless a window scene is `.foregroundActive`, so `setBrightness` then does nothing. `restoreScreen()` calls it anyway and unconditionally removes `savedBrightnessKey`. The user's brightness is lost and `recoverSavedBrightness` cannot repair it. This affects:

- `handleScenePhase(.background)`: the scene is by definition not foreground-active, so every background exit (swipe home, app switch) skips the restore.
- A ring stopped from AlarmKit's banner or Lock Screen while the scene is inactive or in the background (the D-12 case), a low-battery exit or `.alarmChanged` exit while Control Center or a call banner is up.
- The phone-call path: `suspend()` skips the restore, then `resume()` calls `takeScreen()`, which saves the still-dimmed value (often 0) as "the brightness to give back". The final exit then restores darkness.

This breaks BED-02 and D-08. The phone can be left at or near black after Bedside Mode has ended. `FakeScreen.setBrightness` writes even when `brightness` is nil, so `testTheBackgroundEndsBedsideModeAndRestoresTheScreen` cannot see it.

**Fix:** Do three things.

1. Keep a reference to the screen captured at entry and write to it regardless of activation state.
2. Remove the saved key only when the restore is confirmed (a foreground screen exists). The existing `.active` recovery then finishes the job.
3. On re-entry or resume, prefer a still-present saved value over the current reading.

```swift
// takeScreen()
guard let current = screen.brightness else { return false }
let original = defaults.object(forKey: Self.savedBrightnessKey) as? Double ?? current
savedBrightness = original
defaults.set(original, forKey: Self.savedBrightnessKey)

// restoreScreen()
if let saved { screen.setBrightness(saved) }
screen.isIdleTimerDisabled = false
savedBrightness = nil
if screen.brightness != nil { defaults.removeObject(forKey: Self.savedBrightnessKey) }
```

iOS may ignore writes made from the background even with a captured reference. If a device check shows that, restore on `.inactive` (keeping the session) and dim again on `.active`, because `.inactive` always comes before `.background`. Make `FakeScreen` drop writes while it has no foreground screen, and add tests for the background, inactive-stop and suspend/resume paths.

## Warnings

### WR-01: Backgrounding removes the Active Alarm for a ring that is still sounding, when no Bedside session exists

**File:** `Birdi/Services/BedsideCoordinator.swift:188-194, 225-233`

**Issue:** On `.background` with `session == nil`, `handleScenePhase` calls `exitBedside(.background)`, whose else branch does `setRoute(nil)`. If an alarm is ringing with Birdi open, pressing the lock button or switching apps removes the Active Alarm. `RingTracker` has already reported `.began`, so it never comes back and Slide to Wake is gone for that ring. With a session, the same event keeps the Active Alarm (`sessionEnded` only clears `.bedside`), and the class comment says only a slide, the ring ending or the system removes it. AlarmKit's own stop control still works. In Phase 3 this would let the user skip a challenge.

**Fix:**
```swift
case .background:
    guard let session else { return }  // an Active Alarm stays up while its alarm rings
    if session.isSuspended || session.isAudioInterrupted { session.suspend() } else { exitBedside(.background) }
```

### WR-02: Slide to Wake on a different alarm ends the Bedside session for the morning alarm

**File:** `Birdi/Services/BedsideCoordinator.swift:343-350`

**Issue:** `slideToWake()` always calls `exitBedside(.slideToWake)` and `setRoute(nil)`. If a 06:00 alarm or a Wake-Up Check follow-up rings while Bedside Mode waits for 07:00, sliding (the only control on screen) ends the session. The later sunrise and sound never happen, and no notice is left. `handleLive` deliberately keeps the session when the same other alarm is stopped from AlarmKit's banner, so the two stop paths disagree.

Related: the method also clears the route if a second alarm began ringing during the `await`. `SlideToWake`'s `@State isComplete` would carry over if the route changed from one ringing alarm to another, leaving the second slider dead.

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

**File:** `Birdi/Services/BedsideSession.swift:306, 346-348`

**Issue:** The tick loop keeps running under the Active Alarm and writes `targetBrightness` every second. That is 0 when screen sunrise is off, when sunrise is off, or when another alarm rings before the window opens. The user then has to find Slide to Wake on a screen at minimum brightness. Taps cannot peek, because the Active Alarm covers the Bedside view.

**Fix:** Give the session an `isRinging` flag, set from the `.began` handling and cleared on `.ended`. While set, `targetBrightness` should return at least the saved brightness:
```swift
if isRinging { return max(rampBrightness, savedBrightness ?? Self.peekBrightness) }
```

### WR-04: Bedside Mode runs for alarms that will not ring, and never ends on its own after the alarm time

**File:** `Birdi/Services/BedsideCoordinator.swift:88-117`, `Birdi/Services/BedsideSession.swift:324-336`, `Birdi/Views/Home/NextAlarmCardModel.swift:80`

**Issue:** `canStartBedside` checks only the ring toggle and a denied permission. `start()` checks neither that AlarmKit holds the occurrence nor that `fireDate` is still ahead.

- If scheduling failed (limit reached, engine error, paused scheduler), `wasScheduled` stays false. Bedside Mode runs a convincing sunrise for an alarm that never rings.
- A tap on a card up to 30 seconds stale, or an entry alert confirmed late, starts a session whose time has passed. It goes to full brightness at once.
- In both cases no ring event ends the session. A plugged-in phone stays at the last brightness with auto-lock off indefinitely.

**Fix:** Refuse `start()` when `fireDate <= scheduler.now()` or `scheduledTargetID(...) == nil` (with a short message saying the alarm is not scheduled). In `tick()`, exit with a notice once `now` is well past `fireDate` (for example 30 minutes) with no ring observed.

### WR-05: Removed sounds have no migration, and scheduled alarms still name the deleted tone files

**File:** `Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift:75-82`, `Packages/BirdiCore/Sources/BirdiCore/Resync.swift:128-139`

**Issue:** This phase deletes `bright_birdsong.caf`, `rising_tone.caf` and `light_wind`.

- AlarmKit alarms scheduled by an earlier build keep `.named("rising_tone.caf")`. `resyncPlan` matches on (alarm, fire date, kind), so they are never replaced, for up to 14 days. The Phase 1 spike showed an unresolvable name playing the system default tone. A deleted file probably does the same, but that is not verified.
- Stored alarms keep the removed tone ID. New occurrences use the system sound while the editor picker shows "Rising Tone" as selected.
- A stored `light_wind` gives a silent Bedside Mode until the alarm is saved again. The loop fallback in `validated()` only runs on save.

**Fix:** Add a one-time launch migration that rewrites removed IDs (`crisp_chime`, `gentle_birds`), then cancels and reschedules the affected AlarmKit entries. Storing the tone file name in `ScheduledOccurrence` and including it in the resync diff would cover this and future cases.

Related, from Phase 1 and outside this diff: because the diff ignores the tone and label, editing an alarm's tone does not update occurrences already scheduled. Please track this separately; it affects which sound rings.

### WR-06: VoiceOver probably loses Exit and I'm Up once the clock fades

**File:** `Birdi/Views/Bedside/BedsideView.swift:150-161, 196-215`

**Issue:** The "Exit Bedside Mode" and "Show I'm Up" accessibility actions hang on the clock `Text`, which has `.opacity(session.clockOpacity)`. That reaches 0 about 30 seconds into the sunrise, and SwiftUI normally removes fully transparent views from the accessibility tree. The I'm Up button also has `.opacity(0)` until revealed, despite the comment saying it stays in the tree. A VoiceOver user could then neither leave Bedside Mode nor turn the alarm off early. Needs a device check.

**Fix:** Attach the label and actions to the always-present black background container, or floor the accessibility-bearing view at a tiny opacity (`max(session.clockOpacity, 0.011)`).

### WR-07: The Active Alarm cover cannot present while Home has a sheet open

**File:** `Birdi/Views/Bedside/BedsideCover.swift:20`, `Birdi/App/BirdiApp.swift:19-22`

**Issue:** `handleLive` sets the route even when the alarm editor or Settings sheet is open. A root `fullScreenCover` generally cannot present over a sheet shown by a child view, so Slide to Wake is delayed or never appears. `setRoute` still blocks the Wake-Up prompt. The wake-up prompt has a `homeSheetIsOpen` rule for this reason; the new cover has none. A similar race is possible when a follow-up alarm rings while the "Are you up?" cover is being dismissed. AlarmKit's alert still rings and can be stopped. Needs a device check.

**Fix:** Dismiss Home sheets when an Active Alarm route appears (keeping any editor draft), or present the Active Alarm from the topmost presented controller or a separate window.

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

_Reviewed: 2026-12-22T12:20:00Z_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

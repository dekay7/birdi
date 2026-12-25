---
phase: 02-sunrise-engine-audio
reviewed: 2026-12-25T01:38:32Z
depth: standard
files_reviewed: 11
files_reviewed_list:
  - Birdi/App/BirdiApp.swift
  - Birdi/Services/AudioEngine.swift
  - Birdi/Services/BedsideCoordinator.swift
  - Birdi/Services/BedsideSession.swift
  - Birdi/Services/ScreenControlling.swift
  - Birdi/Views/Bedside/ActiveAlarmWindow.swift
  - Birdi/Views/Bedside/BedsideCover.swift
  - BirdiTests/ActiveAlarmWindowTests.swift
  - BirdiTests/AudioEngineTests.swift
  - BirdiTests/BedsideCoordinatorTests.swift
  - scripts/check_guards.sh
findings:
  critical: 0
  warning: 6
  info: 4
  total: 10
  necessity: 0
status: issues_found
---

# Phase 2: Code Review Report

**Reviewed:** 2026-12-25T01:38:32Z
**Depth:** standard
**Files Reviewed:** 11
**Status:** issues_found

## Summary

This review covers the listed files after gap plans 02-13 to 02-15 (base `8d8eb43`). WR-07 and WR-08 are fixed in the code: the Active Alarm now has its own window, and `suspend()` holds the sound. No new critical issue was found. There are two new warnings (WR-09, WR-10) and two new info items (IN-05, IN-06).

| Earlier finding | State |
|---|---|
| WR-01, WR-02, WR-03, WR-04 | Still apply. Line numbers moved. The slider identity part of WR-02 is fixed |
| WR-07 | Fixed (`ActiveAlarmWindow`) |
| WR-08 | Fixed (`hold()` on suspend) |
| IN-01, IN-02 | Still apply. `hold()` covers the background case of IN-01 only |
| WR-05, WR-06, IN-03, IN-04 | Not re-reported: their cited files are outside this scope and did not change since the base. They stay open as recorded |
| CR-01 | Fixed earlier, no regression seen |

**Limits:** No Swift build or test was run (no Swift toolchain here). `scripts/check_guards.sh` passes. `UIKitScreen`, `SystemAudioPlayer`, the call session setup and the two-alarm case in WR-09 need a device to confirm how iOS behaves.

## Warnings

### WR-01: Backgrounding removes the Active Alarm for a ring that is still sounding, when no Bedside session exists

**File:** `Birdi/Services/BedsideCoordinator.swift:190-196, 235-242`

**Issue:** On `.background` with `session == nil`, `handleScenePhase` calls `exitBedside(.background)`, whose else branch does `setRoute(nil)`. The Active Alarm window then hides. `RingTracker` has already reported `.began`, so Slide to Wake does not come back for that ring. With a session, the same event keeps the Active Alarm. AlarmKit's own stop control still works.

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

**File:** `Birdi/Services/BedsideCoordinator.swift:360-367`

**Issue:** `slideToWake()` always calls `exitBedside(.slideToWake)` and `setRoute(nil)`. If another alarm or a Wake-Up Check rings while Bedside Mode waits for 07:00, sliding ends the session. The later sunrise and sound never happen, and no notice is left. Stopping the same alarm from AlarmKit's banner keeps the session, so the two stop paths disagree. The method also clears the route of a second alarm that began ringing during the `await`.

**Fix:**
```swift
await services.engine.stop(id: info.alarmKitID)
if info.alarmKitID == bedsideTargetID { exitBedside(.slideToWake) }
if activeAlarmInfo?.alarmKitID == info.alarmKitID {
    setRoute(session == nil ? nil : .bedside)
}
```
The `.ended` path in `handleLive` then restarts the sound.

### WR-03: The Active Alarm can be shown at brightness 0

**File:** `Birdi/Services/BedsideSession.swift:315-332, 391-403`

**Issue:** The tick loop keeps running under the Active Alarm and writes `targetBrightness` every second. That is 0 when sunrise or screen sunrise is off, or when another alarm rings before the window opens. The user then has to find Slide to Wake on a screen at minimum brightness. A tap cannot peek, because the Active Alarm window covers the Bedside view.

**Fix:** Give the session an `isRinging` flag, set on `.began` and cleared when nothing rings. While set, keep the screen readable:
```swift
private var targetBrightness: Double {
    if isRinging { return max(rampBrightness, savedBrightness ?? Self.peekBrightness) }
    return isPeeking ? max(rampBrightness, Self.peekBrightness) : rampBrightness
}
```
`savedBrightness` can itself be near 0, so use `max(..., Self.peekBrightness)` as the floor too.

### WR-04: Bedside Mode runs for alarms that will not ring, and never ends on its own after the alarm time

**File:** `Birdi/Services/BedsideCoordinator.swift:89-116`, `Birdi/Services/BedsideSession.swift:153-161, 315-335`

**Issue:** `start()` checks neither that AlarmKit holds the occurrence nor that `fireDate` is still ahead. The button's only condition (`NextAlarmCardModel.swift:80`) is the ring toggle and permission.

- If scheduling failed, `wasScheduled` stays false. Bedside Mode runs a sunrise for an alarm that never rings.
- A stale card or a late entry alert confirmation starts a session whose time has passed. It goes to full brightness at once.
- In both cases no ring event ends the session. A plugged-in phone stays lit with auto-lock off.

**Fix:** Refuse `start()` when `fireDate <= scheduler.now()` or `scheduledTargetID(...) == nil`, with a short message. In `tick()`, exit with a notice once `now` is well past `fireDate` (for example 30 minutes) with no ring observed.

### WR-09: When two alarms ring together, ending one drops the other

**File:** `Birdi/Services/BedsideCoordinator.swift:304-326` (also `:60, :106`)

**Issue:** `RingTracker` can report several alarms as alerting, but the coordinator keeps one `ringingAlarmID` and one route. With A ringing, B beginning overwrites both. When B ends while A still rings (two alarms a minute apart, or a Wake-Up Check during another ring):

- `ringingAlarmID` stays `nil`, because B's end clears it and A's `.began` is never repeated.
- The route becomes `nil` or `.bedside`, so A has no Slide to Wake.
- `start()` sees `ringingAlarmID == nil` and lets the pre-alarm sound play over A's tone, which D-14 and D-16 forbid.

No test covers two alarms ringing at once.

**Fix:** Keep the ringing ids in order and fall back to the one still alerting.
```swift
private var ringing: [UUID] = []          // oldest first
var ringingAlarmID: UUID? { ringing.last }

// .began(let id)
ringing.removeAll { $0 == id }
ringing.append(id)

// .ended(let id)
ringing.removeAll { $0 == id }
// ... exit and restart logic as now ...
if activeAlarmInfo?.alarmKitID == id {
    setRoute(session == nil ? nil : .bedside)
    if let next = ringing.last { showActiveAlarm(for: next, entries: entries) }
}
```

### WR-10: A refused session switch leaves the player running while the controller counts it as interrupted

**File:** `Birdi/Services/AudioEngine.swift:91-94, 341-346, 421-424`

**Issue:** When a call begins or ends, `update` calls `start(now:)` on a player that is already playing. `start` sets the volume to 0 (fresh soft start) and then calls `play()`. If `activateSession()` throws, which the design expects iOS may do, `SystemAudioPlayer.play()` returns false without pausing. The result:

- `isInterrupted` is true, but the `AVAudioPlayer` still runs at volume 0, so an audible sound goes silent until a later retry succeeds.
- `hold()` returns early because `isInterrupted` is true, so leaving Birdi neither pauses the player nor gives the session back.

`FakeAudio.play()` sets `isPlaying = false` on refusal, so the tests cannot see this.

**Fix:**
```swift
let started = player.play()
if !started { player.pause() }
isInterrupted = !started
```
In `FakeAudio.play()`, leave `isPlaying` unchanged on refusal, and add a test for a refused switch at call start and call end.

## Info

### IN-01: The audio controller does not notice a player that stopped silently

**File:** `Birdi/Services/AudioEngine.swift:340-346`
**Issue:** Once started, `update` only sets the volume. If playback stops without an interruption notice while Birdi is on screen (a media services reset, for one), the loop stays silent for the rest of the window.
**Fix:** In that branch, call `start(now:)` again when `!player.isPlaying`, with the retry throttle.

### IN-02: `outputVolume()` on `AudioPlaying` is never called

**File:** `Birdi/Services/AudioEngine.swift:35-36, 118-120, 261-268`
**Issue:** The app reads the volume through `BedsideEnvironment.readOutputVolume`, which uses the static `currentOutputVolume()`. The protocol member and `FakeAudio.outputVolumeValue` are dead.
**Fix:** Remove them.

### IN-05: Leftovers from moving the Active Alarm out of the cover

**File:** `Birdi/Services/BedsideCoordinator.swift:22-32, 202-207`
**Issue:**
- `BedsideRoute: Identifiable` and its `id` were for presenting the route as a cover item. The only use left is one test assertion (`BedsideCoordinatorTests.swift:486`).
- In `coverDismissed()`, `if route == .bedside` is never true. `session?.exit` runs `sessionEnded`, which already clears a `.bedside` route, and that route is only set while a session exists.

**Fix:** Drop the conformance (compare the route value in the test) and the unreachable branch.

### IN-06: Guard 14 misses two other ways to mix

**File:** `scripts/check_guards.sh:239`
**Issue:** The guard says `.playAndRecord` must not mix, but it only matches `mixWithOthers`. `.duckOthers` and `.interruptSpokenAudioAndMixWithOthers` (capital M) also make a session mix and would pass.
**Fix:**
```bash
mixing="$(grep -nE '[Mm]ixWithOthers|duck[O]thers' "$AUDIO_ENGINE" | grep -vE 'set[C]ategory\(\.playback,' || true)"
```

---

_Reviewed: 2026-12-25T01:38:32Z_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

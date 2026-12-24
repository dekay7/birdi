# Phase 2: Sunrise Engine & Audio - Research

**Researched:** 2026-12-20
**Domain:** iOS 26+ foreground "bedside clock" app mode: UIKit screen brightness and idle timer, AVAudioSession routing and interruptions, AlarmKit alert detection, pure-Swift ramp math in BirdiCore, CC0 / CC BY sound sourcing and encoding
**Confidence:** MEDIUM (Apple-documented facts are HIGH; audio routing with `.playAndRecord`, AAC loop gaplessness and several iOS 27 behaviors can only be proven on the TestFlight device)

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

Project-level decisions DEC-01 to DEC-14 in `.planning/PROJECT.md` and the Phase 1 decisions D-01 to D-08 apply and are not repeated (notably D-03: I'm Up opens at T minus the sunrise duration, or 30 min when sunrise is off).

#### Sunrise look and ramp
- **D-01:** The sunrise is a full-screen warm wash: one flat color that warms from deep red-orange (1800K) to soft white (5500K) while brightness rises from 0% to 100%. No horizon or gradient shape in Phase 2.
- **D-02:** The ramp follows an eased curve: slow start, faster finish. It stays very dim for roughly the first third of the window and reaches 100% brightness and 5500K exactly at T=0. The curve is a pure function in BirdiCore so it can be unit tested on Linux.
- **D-03:** The I'm Up button is hidden during the sunrise. A tap on the screen reveals it. It stays low-contrast so it does not glare in the dark. I'm Up behaves as Phase 1 defined it (cancels that day's ring).

#### Bedside screen and lifecycle
- **D-04:** Tapping Bedside Mode on the Next Alarm card enters at once, even when the alarm is many hours away. The screen is black with the dim clock until the sunrise window starts, then the sunrise and audio begin at T minus the sunrise duration.
- **D-05:** The Bedside clock is large digits, deep red, very dim, hours and minutes only (no seconds). It drifts a few pixels each minute for burn-in protection (BED-04). Exact size, weight and color are Claude's discretion within "very dim red, OLED friendly".
- **D-06:** Tap to peek makes the clock slightly brighter for 5 seconds and shows the alarm time and an exit hint, then fades back to black. Swipe up exits.
- **D-07:** Entering Bedside Mode while unplugged shows one warning with Continue and Cancel. Below 15% battery while unplugged, Bedside Mode exits automatically with "Bedside Mode paused to save battery. Your alarm is still set." (BED-03). No battery readout on the Bedside screen.
- **D-08:** Entering saves the current brightness and disables auto-lock. Every exit path (swipe up, low battery, alarm dismissed) restores the saved brightness exactly and re-enables auto-lock, with no minimum floor (BED-02).
- **D-09:** SunriseEngine re-applies the target brightness on a timer so iOS Auto-Brightness cannot undo the ramp (SUN-02). It sends throttled updates (10 to 15 s) to the injected `NoOpLightControlService`, and HomeKit light rows stay hidden or disabled in the editor (SUN-03).

#### Alarm firing in the app
- **D-10:** At T=0 while Bedside Mode is open, the sunrise hands off to the full-screen Active Alarm view with Slide to Wake, and AlarmKit's own alert and tone ring as usual. Birdi never replaces or suppresses AlarmKit's ring (ACT-04 stands as written).
- **D-11:** Slide to Wake stops the alarm, exits Bedside Mode and restores brightness and auto-lock. Phase 3 will put Heavy Sleeper challenges in front of this step, so the view should leave room for that.
- **D-12:** Birdi detects the alarm firing through `alarmUpdates`. The same detection covers the case where the alarm is stopped from AlarmKit's own banner or Lock Screen: Birdi should still exit Bedside Mode and restore brightness.

#### Pre-alarm audio feel
- **D-13:** The loop starts at the window start, silent, and fades in on the same eased curve as the brightness, reaching the alarm's `preAlarmMaxVolume` exactly at T=0. Light and sound wake the user together.
- **D-14:** At T=0 the loop is cut with a very short fade-out of about 1 second as AlarmKit starts ringing, so the two sounds do not overlap.
- **D-15:** Playback volume is the alarm's max volume scaled by the device's own volume. Birdi never changes system volume. Audio goes to the speaker unless wired headphones are connected (AUD-02, `.playback` session). If the device volume is at or near zero when Bedside Mode is entered, show a one-time warning on entry.
- **D-16:** A phone call interruption pauses the loop and resumes it only if the call ends before T=0 (AUD-03). No pre-alarm audio plays outside Bedside Mode (AUD-01).

#### Sound library sourcing
- **D-17:** Claude finds candidate recordings in CC0 and CC BY sources (such as Freesound), and builds a shortlist per sound with title, author, source URL, license and link. The user approves by listening. Claude then trims, loops (seamless, 1 to 3 minutes for loops) and encodes the approved files and fills `sounds.json`. No NC or ND licenses.
- **D-18:** The 4 generated placeholder tones are kept or replaced per tone. The user listens to them first and keeps any that sound right (they stay CC0 from the generator). The rest are replaced by real recordings under the same IDs and file names, so no code change is needed. The 6 pre-alarm loops are all new `.m4a` files with the IDs in SND-01.
- **D-19:** AlarmKit tone constraints from the Phase 1 spike still apply: tone files keep their extension in `named()`, are 25 s or shorter, and the final tone format stays CAF. The CI license check must pass with the final manifest.

#### Settings copy
- **D-20:** Settings gets a short Bedside Mode section with three short paragraphs: the phone stays unlocked in Bedside Mode, a brief Guided Access setup tip, and keep the phone uncovered on the nightstand (SET-02).
- **D-21:** Settings, then About, then Acknowledgements is generated from `sounds.json` and lists title, author, source URL and license for every sound (SET-03).
- **D-22:** The Alarm Editor's current Bedside copy ("arrives in a later update") must change to say plainly that sunrise and the pre-alarm sound play only while Bedside Mode is on (`BedsideModeCopy` in `SunriseAudioSections.swift`).

### Claude's Discretion
- Exact clock typography, size and red value (D-05).
- Exact wording of the unplugged and low-volume warnings (D-07, D-15).
- Peek brightness level and fade timing (D-06).
- Internal structure of SunriseEngine and AudioEngine, and how Bedside Mode state is held.

### Deferred Ideas (OUT OF SCOPE)
- Rising horizon gradient for the sunrise (glow rising from the bottom, darker sky above). The user wants it kept as a possible later upgrade to the full-screen wash. Candidate for Phase 6 (UX Curation & Polish).
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| BED-01 | Start Bedside Mode from Next Alarm card; pure black cover, ultra-dim red clock, tap peeks, swipe up exits | Root-level cover coordinator, `persistentSystemOverlays`/`defersSystemGestures`, clock format, gesture conflict notes (Architecture, Pitfalls 4, 5) |
| BED-02 | Save brightness and disable auto-lock on enter; restore on every exit | `ScreenControlling` seam; Apple doc: brightness persists after app closes until device lock; persisted crash-recovery key (Pattern 4, Pitfall 1) |
| BED-03 | Unplugged warning on entry; auto-exit below 15% with exact message | Pure `BatteryGuard` rule in BirdiCore, `UIDevice` battery monitoring, integer-percent compare (Pattern 5, Pitfall 7) |
| BED-04 | Clock drifts a few pixels each minute | Deterministic pure `ClockDrift` function (Pattern 6) |
| SUN-01 | Ramp 1800K to 5500K and 0% to 100% brightness inside the T-X window, with I'm Up | `SunriseCurve` + Kelvin-to-RGB (Pattern 1, 2), window start reuses `imUpWindowStart` |
| SUN-02 | Timer re-applies target brightness against Auto-Brightness | 1 s tick re-applies from wall clock (Pattern 3) |
| SUN-03 | NoOp light service injected, throttled 10-15 s updates, HomeKit rows hidden | Protocol has no per-step method today: needs an additive method (Decision D3); editor has no HomeKit rows yet (verified) |
| AUD-01 | Pre-alarm loop fades in to `preAlarmMaxVolume`; nothing plays outside Bedside Mode | `AudioEngine` owned by the Bedside session only; level = max x eased(progress) (Pattern 7) |
| AUD-02 | `.playback` session, speaker override unless wired headphones | **Conflict with Apple docs**: `overrideOutputAudioPort(.speaker)` is documented for `.playAndRecord` only (Decision D1) |
| AUD-03 | Pause on phone call, resume if call ends before T=0 | Legacy `interruptionNotification` (works under Xcode 26 CI), iOS 27 deprecates it (Decision D2), watchdog retry (Pattern 8) |
| ACT-04 | Full-screen Active Alarm view with Slide to Wake when alarm fires in foreground | `.alerting` detection through a shared live-alarm feed, `AlarmManager.stop(id:)` via a new engine method (Pattern 9) |
| SND-01 | Final 6 loops (.m4a) and 4 tones (.caf), CC0/CC BY, manifest check passes | Verified candidate shortlist, ffmpeg loop pipeline run on this host, `check_sounds.py` hardening (Sound Sourcing section) |
| SET-02 | Settings Bedside Mode section: stays unlocked, Guided Access tip, keep uncovered | Copy and placement notes (Pattern 11); copy rules (no em dash) |
| SET-03 | Settings > About > Acknowledgements generated from `sounds.json` | `SoundCatalog` already decodes all fields; CC BY "indicate changes" footnote (Pattern 11) |
</phase_requirements>

## Summary

Phase 2 is almost entirely new, mostly iOS-only code plus a small set of pure functions that belong in BirdiCore so they run under `swift test` on Linux: the eased ramp curve, a Kelvin-to-RGB conversion, the wake-window math, the audio level and fade-out curves, the battery auto-exit rule, the burn-in drift offset, and a "ring tracker" that turns AlarmKit live-alarm snapshots into began/ended events. Everything iOS-specific (brightness, idle timer, `AVAudioSession`, `AVAudioPlayer`, battery monitoring) sits behind small protocols (`ScreenControlling`, `AudioPlaying`, `BatteryReading`) so the Bedside session logic is tested with fakes on macOS CI, the same way Phase 1 tested the scheduler with `FakeAlarmEngine`. No third-party packages are needed.

Research found **four places where the locked text and the platform disagree**, which the planner must resolve before writing tasks (see "Decisions Needing Confirmation"): (D1) AUD-02/D-15 say `.playback` plus a speaker override, but Apple documents `overrideOutputAudioPort(.speaker)` only for `.playAndRecord`; (D2) iOS 27 deprecates `AVAudioSession.interruptionNotification`, yet CI builds with Xcode 26 so the new iOS 27 notifications cannot be compiled; (D3) `LightControlService` has no per-step method, so SUN-03's "throttled updates" has nothing to call; (D4) Apple documents that a brightness change survives closing the app until the device locks, so restore must also run on background and on next launch, not only on in-app exit paths. Two product questions also surface (audio window when sunrise is off; what the Wake-Up Check prompt does right after Slide to Wake).

The sound library is realistic: seven CC0 candidates were opened on Freesound this session and their licenses, durations and formats read from the pages, and an ffmpeg loop-and-encode pipeline was run on this machine and produced an AAC `.m4a` of exactly 60.000 s. The user listening gate in D-17 remains the real critical path for SND-01.

**Primary recommendation:** Build a single root-level `BedsideCoordinator` (one `fullScreenCover(item:)` with a `bedside` / `activeAlarm` route, the same pattern as `WakeUpPromptCover`) that owns a `BedsideSession`; drive every visual and audio level as a pure function of `scheduler.now()` (never accumulate state), put the math in BirdiCore with Swift Testing tests first, and gate the audio routing and loop seam behind an explicit TestFlight device checkpoint.

## Decisions Needing Confirmation (read before planning)

| # | Finding | Why it matters | Recommendation |
|---|---------|----------------|----------------|
| D1 | AUD-02 and D-15 say "`.playback` session" with a speaker override. Apple's doc for `overrideOutputAudioPort(_:)` says: "If your app uses the `playAndRecord` category, calling this method with the `speaker` option causes the system to route audio to the built-in speaker and microphone regardless of other settings." It documents no effect for `.playback`. [CITED: developer.apple.com/documentation/avfaudio/avaudiosession/overrideoutputaudioport(_:)] | With `.playback` there is no documented way to keep audio off idle Bluetooth earbuds. AUD-02's purpose (do not route silently to earbuds) would not be met. | Use `.playAndRecord` + `.defaultToSpeaker`, mode `.default`, and no Bluetooth options, then call the override only as a re-apply after route changes. Wired headphones stay used (headphones are always honored). Mark as `[ASSUMED]` until a TestFlight check with Bluetooth earbuds connected and idle. Fallback if it fails on device: `.playback` and show a warning when the current route is Bluetooth. User must approve the wording change of AUD-02 (requirement text names `.playback`). |
| D2 | Apple's "Handling audio interruptions": "In iOS 27 ... and later, AVAudioSession posts a set of life-cycle notifications ... In later releases, the system deprecates this notification [interruptionNotification]". [CITED: developer.apple.com/documentation/avfaudio/handling-audio-interruptions] CI selects `ls -d /Applications/Xcode_26*.app` [VERIFIED: .github/workflows/ci-macos.yml], so iOS 27 symbols do not compile in CI. The user's device runs iOS 27.2.1 [VERIFIED: 01-SPIKE.md header]. | A call-end signal can be lost; the new API exists precisely because "the system can't deliver an end event". | Observe the legacy `interruptionNotification` (compiles under Xcode 26, deployment target is iOS 26.0) AND add a watchdog: while the session believes it is interrupted and `now < T0`, retry `setActive(true)` + `play()` every ~5 s; this works whether or not the end event arrives. Adopt the iOS 27 notifications later when CI moves to Xcode 27. |
| D3 | `LightControlService` has only `isAvailable()`, `beginSunrise(duration:accessoryIDs:)`, `cancelSunrise()` [VERIFIED: Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift lines 7-14]. SUN-03 requires SunriseEngine to "send throttled updates"; HKT-03 (Phase 5) needs a per-step hook ("Before each 10 to 15 second brightness step"). | Nothing to call for a step. | Add one additive method to the protocol in BirdiShared: `func apply(brightness: Double, kelvin: Double, accessoryIDs: [UUID]) async throws`, with a protocol-extension default no-op and an explicit no-op in `NoOpLightControlService`. Update `ServiceStubTests.swift`. Keep BirdiShared framework-free. |
| D4 | Apple: "Brightness changes remain in effect until the person locks their device, even if the person closes your app before then. The next time the person unlocks the device, the system restores the brightness setting." [CITED: developer.apple.com/documentation/uikit/uiscreen/brightness] | Leaving the app (scene `.background`), a crash, or jetsam while brightness is 0.0 leaves the phone dark until the next lock. | Restore on scene `.inactive/.background` too, store the saved value in UserDefaults at entry (clear on exit), and restore any stale value on next launch. |
| D5 | When sunrise is OFF the editor hides Duration, and `imUpWindowStart` uses a fixed 30 minutes [VERIFIED: Packages/BirdiCore/Sources/BirdiCore/AlarmActions.swift:77 `private let fixedImUpWindowMinutes = 30`, :85 `let minutes = spec.sunriseEnabled ? spec.sunriseDurationMinutes : fixedImUpWindowMinutes`]. CONTEXT is silent on whether pre-alarm audio plays when sunrise is off. | Without a rule, audio-only alarms either never play or use an invisible duration. | Recommend the audio window equals `imUpWindowStart ... fireDate` (the same window the I'm Up button uses), so sunrise off + sound on = 30 minute audio fade. Needs a one-line user confirmation. |
| D6 | The "Are you up?" prompt is active "from the moment its alarm rings until its follow-up alarm rings" [VERIFIED: Birdi/Services/WakeUpPromptCoordinator.swift doc comment]. After Slide to Wake closes the Active Alarm cover, the prompt can appear at once. | A just-woken user sees "Are you up?" immediately. | Do not auto-confirm (that would defeat the check). Keep Phase 1 behavior; make the prompt wait while Bedside/Active Alarm is on screen (see Pitfall 6). Mention to the user as accepted UX. |

## Architectural Responsibility Map

This is an on-device app with no server; "tiers" are layers of the app.

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Ramp curve, Kelvin-to-RGB, window phase, audio level, fade-out, battery rule, clock drift, ring tracking | BirdiCore (pure Swift, Linux-tested) | none | Established pattern (D-02): all time-based rules are pure and tested without a device |
| Brightness save/set/restore, idle timer, battery monitoring | iOS app layer behind protocols (`ScreenControlling`, `BatteryReading`) | BirdiCore decides *when* | UIKit-only; fakes make the lifecycle testable on CI |
| Pre-alarm loop playback, routing, interruptions | iOS app layer `AudioEngine` behind `AudioPlaying` | BirdiCore computes level | AVFoundation-only |
| Alarm ring truth (ring, stop, source of truth) | AlarmKit via `AlarmEngine` | Birdi UI only reacts | DEC-01/core value: Birdi never blocks or replaces AlarmKit |
| Bedside / Active Alarm presentation | SwiftUI root cover coordinator | `WakeUpPromptCoordinator` yields | One cover at a time (Pitfall 6) |
| Smart-light mirroring | BirdiShared `LightControlService` (NoOp) | Phase 5 HomeKit | DEC-07 seam |
| Sound files, license facts, credits | Bundle + `sounds.json` | `check_sounds.py` in CI, About screen reads `SoundCatalog` | Single source of truth, fails closed |

## Standard Stack

### Core (all Apple system frameworks, no new packages)
| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| UIKit (`UIScreen`, `UIApplication`, `UIDevice`) | iOS 26 SDK (Xcode 26 on CI) | Brightness, idle timer, battery | The only APIs that do this; `UIScreen.main` is deprecated, obtain the screen from the window scene [CITED: developer.apple.com/documentation/uikit/uiscreen-deprecated-symbols] |
| AVFoundation (`AVAudioSession`, `AVAudioPlayer`) | iOS 26 SDK | Loop playback, routing, interruptions | `AVAudioPlayer.numberOfLoops = -1` + `volume` is the simplest correct tool for a looping file; volume is relative to the system volume, which is exactly D-15 |
| AlarmKit (`AlarmManager.stop(id:)`, `alarmUpdates`) | iOS 26.0+ | Detect ring, stop on Slide to Wake | Already used by `AlarmKitEngine` |
| SwiftUI (`fullScreenCover(item:)`, `TimelineView`, `DragGesture`) | iOS 26 | Bedside screen, sunrise wash, Slide to Wake | Matches existing UI |
| Swift Testing (BirdiCore) / XCTest (BirdiTests) | Swift 6.2 / Xcode 26 | Tests | Existing infrastructure [VERIFIED: 01-VALIDATION.md] |

### Supporting (tooling for the sound pipeline, not shipped)
| Tool | Version | Purpose | When to Use |
|------|---------|---------|-------------|
| ffmpeg | 9.0.2 on this host [VERIFIED: `ffmpeg -version`], encoders `aac`, `libfdk_aac`, `pcm_s16be`, `pcm_s16le`, muxers `caf`, `ipod`, `mp4` [VERIFIED: ffmpeg -encoders/-muxers] | Trim, crossfade-loop, encode AAC `.m4a`, probe | Loop production |
| Python 3 stdlib (`wave`, `struct`) | 3.15.2 [VERIFIED: `python3 --version`] | Write CAF tones with the repo's proven `caf_bytes()` | Tone replacement (the writer already rang on device) |

### Alternatives Considered
| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| `AVAudioPlayer` loop | `AVAudioEngine` + `AVAudioPlayerNode` with a scheduled buffer `.loops` | Sample-accurate loop but a 3 min stereo PCM buffer is about 64 MB (180 s x 44100 x 2 ch x 4 B); use only if a device test shows an audible gap with AVAudioPlayer |
| `.playAndRecord` + `.defaultToSpeaker` | `.playback` + warning when route is Bluetooth | `.playback` is what the requirement text names but has no documented speaker override (D1) |
| Legacy `interruptionNotification` | iOS 27 life-cycle notifications | Cleaner, but needs Xcode 27 SDK; CI is Xcode 26 (D2) |
| `UIScreen.brightness` via window scene | none | There is no alternative API for brightness |

**Installation:** none. `project.yml` already globs `Birdi` as sources; new files under `Birdi/` and `Packages/BirdiCore/Sources/BirdiCore/` are picked up by `xcodegen generate`. No `UIBackgroundModes` change is recommended (see Open Question 3). No Info.plist key is needed for playback; microphone permission is not triggered by setting a category [ASSUMED] (device-check it once; Phase 3 adds microphone use for Mantra anyway).

**Version verification:** no registry packages. Tool versions above were read from this machine on 2026-12-20.

## Package Legitimacy Audit

No external packages are installed in this phase (Apple system frameworks and the existing BirdiCore/BirdiShared local packages only). The `gsd-tools query package-legitimacy check` run is not applicable.

| Package | Registry | Age | Downloads | Source Repo | Verdict | Disposition |
|---------|----------|-----|-----------|-------------|---------|-------------|
| none | n/a | n/a | n/a | n/a | n/a | n/a |

**Packages removed due to [SLOP] verdict:** none
**Packages flagged as suspicious [SUS]:** none

## Architecture Patterns

### System Architecture Diagram

```
 Next Alarm card "Bedside Mode" button
        |  (alarmID, fireDate of the soonest occurrence, from NextAlarmCardModel)
        v
 BedsideCoordinator (MainActor, @Observable, root-level)  <--- scenePhase from BirdiApp
   route: nil | .bedside(session) | .activeAlarm(ringing)         |
        |                                                          |
        |-- entry gates: battery warning (unplugged), volume warning (~0), battery < 15% refuses entry
        v
 BedsideSession (one per entry; holds target occurrence + saved brightness)
   |  1 s tick, all state = f(now) from scheduler.now()
   |-----------------------------------------------------------------------+
   |            BirdiCore pure functions                                   |
   |   WakeWindow.phase(now)  -> waiting | ramping(p) | finished           |
   |   SunriseCurve.eased(p) -> brightness b, kelvin, RGB                  |
   |   AudioLevel.level(p, max) / fadeOut(since T0)                        |
   |   BatteryGuard.shouldExit(level, isUnplugged)                         |
   |   ClockDrift.offset(minuteIndex)                                      |
   |-----------------------------------------------------------------------+
   |        |                    |                        |
   v        v                    v                        v
 ScreenControlling     AudioEngine (AudioPlaying)   LightControlService      Clock view
 brightness, idle      AVAudioSession + loop        (NoOp) apply(...) every   (SwiftUI, dim red,
 timer (restore on     interruption observer +      10-15 s                    drifting)
 every exit path)      watchdog
                                   
 AlarmEngine.liveAlarmChanges()  --(single AlarmKit subscription, fanned out by AlarmScheduler)-->
   recorder.noteLive (existing)  +  RingTracker (new)
        |  .began(alarmKitID)  -> route = .activeAlarm ; AudioEngine fade-out 1 s ; sunrise holds 100%
        |  .ended(alarmKitID)  -> exit Bedside, restore brightness/idle timer, close cover
        v
 ActiveAlarmView: label + time, Slide to Wake -> engine.stop(id:) -> resync/recorder writes WakeRecord
   (Phase 3 inserts the Heavy Sleeper challenge before the stop)

 I'm Up (revealed on tap) -> library.imUp(alarm, occurrence:) -> exit Bedside (fade audio, restore)
 Swipe up -> exit Bedside (fade audio, restore)
 WakeUpPromptCoordinator: stays closed while route != nil (Pitfall 6)
```

### Recommended Project Structure
```
Packages/BirdiCore/Sources/BirdiCore/
├── SunriseCurve.swift        # eased(), kelvinRGB(), SunriseFrame
├── WakeWindow.swift          # start/end, phase(at:), progress, built on imUpWindowStart
├── AudioLevel.swift          # level(progress,max), fadeOut(since:), soft-start on late entry
├── BatteryGuard.swift        # shouldExit(level:isUnplugged:), entry decision
├── ClockDrift.swift          # deterministic offset per minute index
├── RingTracker.swift         # live snapshots -> began/ended events for target alarm IDs
Packages/BirdiCore/Tests/BirdiCoreTests/  # one Swift Testing file per file above
Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift  # + apply(...) (D3)
Birdi/Services/
├── ScreenControlling.swift   # protocol + UIKit impl + Fake (window-scene screen)
├── BatteryMonitor.swift      # protocol + UIDevice impl + Fake
├── AudioEngine.swift         # protocol AudioPlaying + AVAudioPlayer impl + Fake
├── SunriseEngine.swift       # tick loop: brightness re-apply, light service throttle
├── BedsideSession.swift      # lifecycle, exit paths, saved-brightness persistence
├── BedsideCoordinator.swift  # route, entry gates, ring events, ties to prompt coordinator
├── AlarmEngine.swift         # + func stop(id:) (AlarmKitEngine: AlarmManager.shared.stop)
Birdi/Views/Bedside/
├── BedsideView.swift         # black screen, clock, peek, swipe up, sunrise wash, I'm Up
├── ActiveAlarmView.swift     # label, time, SlideToWake (leaves a slot for Phase 3)
├── SlideToWake.swift
Birdi/Views/Settings/
├── BedsideSettingsSection.swift  # SET-02
├── AcknowledgementsView.swift    # SET-03 (About > Acknowledgements)
scripts/
├── make_loop.sh or make_loops.py # crossfade + AAC encode, ffprobe checks
└── check_sounds.py               # + loop must be .m4a, tone must be .caf, SND-01 ids present
```

### Component responsibilities (file mapping)

| Component | Responsibility | Touches existing code |
|-----------|---------------|-----------------------|
| `BedsideCoordinator` | Holds `route`, entry gates, owns one `BedsideSession`, reacts to `RingTracker` events and scene phase | `AppServices` (create + inject), `BirdiApp` (add cover), `NextAlarmCard` (button), `WakeUpPromptCoordinator` (yield) |
| `RingTracker` (BirdiCore) | Pure reducer: given target AlarmKit IDs and consecutive `[LiveAlarm]` snapshots, emits `.began` / `.ended` | `LiveAlarm`, `LiveAlarmState` |
| `AlarmScheduler` live feed | Today `liveObserver` is a single closure used by the recorder [VERIFIED: AlarmScheduler.swift line 74, AlarmEventRecorder.swift line 51]; make it a list so there is still exactly one `alarmUpdates` subscription | `AlarmScheduler.startObserving`, `AlarmEventRecorder.install` |
| `AlarmEngine.stop(id:)` | New protocol method; `AlarmKitEngine` calls `AlarmManager.shared.stop(id:)`; `FakeAlarmEngine` removes it and sets state | `AlarmEngine.swift`, `AlarmKitEngine.swift` |
| `BedsideModeCopy` | Replace the two "arrives in a later update" strings (D-22) | `SunriseAudioSections.swift` |

### Pattern 1: Eased curve (BirdiCore, pure)
**What:** One ease-in function shared by brightness, color temperature and volume (D-02, D-13).
**Choice:** cubic ease-in `t^3`: at one third of the window it is 3.7%, at two thirds 29.6%, at 1.0 exactly 1.0, which matches "very dim for roughly the first third". Keep the exponent a named constant so it can be tuned on a real morning (Claude's discretion).
```swift
import Foundation

public enum SunriseCurve {
    public static let startKelvin = 1800.0
    public static let endKelvin = 5500.0
    public static let exponent = 3.0

    /// Slow start, fast finish. Input and output are clamped to 0...1; eased(1) is exactly 1.
    public static func eased(_ progress: Double) -> Double {
        let t = min(max(progress, 0), 1)
        return t >= 1 ? 1 : pow(t, exponent)
    }

    public static func kelvin(at progress: Double) -> Double {
        startKelvin + (endKelvin - startKelvin) * eased(progress)
    }
}
```
Test: `eased(0) == 0`, `eased(1) == 1`, strictly increasing, `eased(1/3) < 0.05`, monotone under random sampling, input outside 0...1 clamped.

### Pattern 2: Kelvin to RGB (BirdiCore, pure)
**What:** Tanner Helland's blackbody approximation (valid 1000 K to 40000 K). Constants were typed from the published formula and cross-checked: the function reproduces (255, 159, 70) at 2500 K, the value the `tempergb` crate documents for 2500 K (seen in search results) [VERIFIED: ran the formula in Python on this host]. Values for this phase [VERIFIED: ran on this host]: 1800 K = (255, 126, 0), 4000 K = (255, 206, 166), 5500 K = (255, 237, 222).
```swift
// t = kelvin / 100
public func kelvinRGB(_ kelvin: Double) -> (r: Double, g: Double, b: Double) {   // each 0...1
    let t = min(max(kelvin, 1000), 40000) / 100
    let r = t <= 66 ? 255 : 329.698727446 * pow(t - 60, -0.1332047592)
    let g = t <= 66 ? 99.4708025861 * log(t) - 161.1195681661
                    : 288.1221695283 * pow(t - 60, -0.0755148492)
    let b = t >= 66 ? 255 : (t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307)
    func unit(_ v: Double) -> Double { min(max(v, 0), 255) / 255 }
    return (unit(r), unit(g), unit(b))
}
```
Test the three values above to within 1/255. `[ASSUMED]` that these constants match the original post exactly (the post itself returned HTTP 403 to the fetch tool); the 2500 K cross-check makes a transcription error unlikely.

**Screen-wash caveat (flag for device check):** hardware brightness 0.0 on an OLED iPhone is dim but not off, and at T=0 of the ramp the screen must continue seamlessly from the pure-black Bedside screen. Recommended draw: pixel color = `kelvinRGB * min(1, eased * 6)` for the first ~17% of the eased value, then full amplitude, so the first frame is true black and the hardware brightness carries the rest. This is `[ASSUMED]` look tuning; D-01 only locks "one flat color".

### Pattern 3: Window, tick, and "state is a function of now"
**What:** `WakeWindow(start: imUpWindowStart(fireDate:spec:), end: fireDate)`; `progress(at:)` is 0 before start, 1 at or after end; `phase(at:)` returns `.waiting`, `.ramping(progress)`, `.finished`. Every tick recomputes everything from `scheduler.now()`; nothing is accumulated, so a call, a background trip or a late entry lands on the right value with no catch-up logic (this is also why D-04 "enter many hours early" is cheap).
**Tick:** 1 s `Task.sleep` loop (injected sleeper like `WakeUpPromptCoordinator.Sleeper` so tests control time). Each tick: compute frame, set `ScreenControlling.brightness` (this is the SUN-02 re-apply; it fixes any Auto-Brightness drift within 1 s), update the wash color, set audio volume. The light service is throttled to one `apply` per 12 s (inside the 10-15 s band) plus a final `apply` at T=0.
**Late entry:** if entered mid-window, start audio with a 3 s soft-start multiplier (`min(1, secondsSinceStart / 3)`) so a user who enters 10 minutes into the window is not hit with an instant 4% step.
**Handoff:** at `now >= T0` the wash holds 100% / 5500 K until `RingTracker` reports `.began`; do not blank the screen in the gap (spike measured the alert about 1 s after T0 [VERIFIED: 01-SPIKE.md row 4: "alerting first seen at 13:28:13, scheduled for 13:28:12, late by 1 s"]).

### Pattern 4: Brightness and idle timer behind a seam
```swift
@MainActor protocol ScreenControlling: AnyObject {
    var brightness: CGFloat { get set }
    var isIdleTimerDisabled: Bool { get set }
}

@MainActor final class UIKitScreen: ScreenControlling {
    // UIScreen.main is deprecated; take the screen from the foreground window scene.
    private var screen: UIScreen? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen
    }
    var brightness: CGFloat {
        get { screen?.brightness ?? 0.5 }
        set { screen?.brightness = newValue }
    }
    var isIdleTimerDisabled: Bool {
        get { UIApplication.shared.isIdleTimerDisabled }
        set { UIApplication.shared.isIdleTimerDisabled = newValue }
    }
}
```
`BedsideSession.exit(reason:)` is the only place that restores (single exit funnel, idempotent, `defer`-style) and is called from: swipe up, I'm Up, low battery, `RingTracker.ended`, Slide to Wake, scene `.background`/`.inactive` (after a short grace; see Pitfall 1), and launch recovery. At entry write `birdi.bedside.savedBrightness` to UserDefaults; at exit clear it; `AppServices.make` restores a stale value (D4). Apple notes `isIdleTimerDisabled` should be reset when the need ends [CITED: developer.apple.com/documentation/uikit/uiapplication/isidletimerdisabled].

### Pattern 5: Battery rule (BirdiCore, pure) and monitor
```swift
public enum BatteryGuard {
    public static let exitBelowPercent = 15
    /// level is UIDevice.batteryLevel (0...1, or -1 when unknown). Unknown never exits.
    public static func shouldExit(level: Double, isUnplugged: Bool) -> Bool {
        guard isUnplugged, level >= 0 else { return false }
        return Int((level * 100).rounded()) < exitBelowPercent
    }
}
```
Integer percent compare because `Float` 0.15 is 0.15000000596 as a `Double` and a raw `< 0.15` check is wrong at exactly 15% (Pitfall 7). `UIDevice.current.isBatteryMonitoringEnabled = true` must be set first; otherwise "battery state is unknown and the value of this property is -1.0" [CITED: developer.apple.com/documentation/uikit/uidevice/batterylevel]. Unplugged = `batteryState == .unplugged`. Observe `UIDevice.batteryLevelDidChangeNotification` and `batteryStateDidChangeNotification`, and also check on every tick (cheap). Simulator returns -1 so the unplugged warning must not show there (treat unknown as plugged in).
**Entry below 15% unplugged:** do not enter; show the same "paused to save battery" message (recommendation; Claude's discretion for wording).

### Pattern 6: Clock drift (BirdiCore, pure)
Deterministic offset so it is testable and needs no RNG: derive from the integer minute index (`Int(date.timeIntervalSince1970 / 60)`) with a small integer hash (for example a SplitMix64 step), map to dx, dy in `-radius...radius` (radius about 8 pt), and guarantee the offset differs from the previous minute's. Tests: deterministic, bounded, consecutive minutes differ, covers all four quadrants over 1,000 minutes. Animate the move with a 2 s ease so the shift is not a visible jump.

### Pattern 7: Audio level and fade-out (BirdiCore, pure)
`level = preAlarmMaxVolume * SunriseCurve.eased(progress)` (D-13, reaches max exactly at T=0); after T0: `level * max(0, 1 - (now - T0) / 1.0)` (D-14); `AVAudioPlayer.volume` is relative to the system volume, so no system volume is touched (D-15). `AudioConfig` defaults [VERIFIED: Packages/BirdiCore/Sources/BirdiCore/Configs.swift:80 `preAlarmMaxVolume: Float = 0.4`]. Stop and `setActive(false, options: .notifyOthersOnDeactivation)` once the fade ends.
Volume warning (D-15): read `AVAudioSession.sharedInstance().outputVolume` at entry; "at or near zero" threshold suggestion `< 0.05`; show once per entry. `[ASSUMED]` that `outputVolume` is valid before the session is activated; read it after the first `setActive(true)` to be safe.

### Pattern 8: AudioEngine session, routing, interruptions
```swift
// Source: Apple docs for overrideOutputAudioPort / defaultToSpeaker (see Decision D1)
let session = AVAudioSession.sharedInstance()
try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
try session.setActive(true)
func applyRoute() {
    let wired = session.currentRoute.outputs.contains { $0.portType == .headphones }
    try? session.overrideOutputAudioPort(wired ? .none : .speaker)
}
// re-run applyRoute() on AVAudioSession.routeChangeNotification
```
- Do **not** pass `.allowBluetooth`, `.allowBluetoothA2DP` or `.mixWithOthers`. Forum reports say A2DP output is not available in `.playAndRecord` without `.allowBluetoothA2DP`, but behavior varies by iOS version (reports differ for iOS 15 vs 17) [CITED: developer.apple.com/forums/thread/5787 and /thread/737904, via search summaries] so this is `[ASSUMED]` and is the first item on the device checklist.
- Loop: `AVAudioPlayer(contentsOf:)`, `numberOfLoops = -1`, `prepareToPlay()`, `volume = 0` then `play()` at window start.
- Interruptions (D2): observe `AVAudioSession.interruptionNotification`; `.began` -> mark `interrupted`; `.ended` -> if `now < T0` and the session is still wanted, `setActive(true)` then `play()`. Apple's sample resumes only with `.shouldResume`; for this use case resume on `.ended` regardless when `now < T0`, because a missed or option-less end must not leave the room silent. Add the watchdog from D2.
- The alarm may itself interrupt the session at T0; after `now >= T0` never resume.
- Wired headphones unplugged mid-window: `routeChangeNotification` reason `.oldDeviceUnavailable` -> re-run `applyRoute()` and `play()` (players commonly pause on this) `[ASSUMED]`.
- Fake: `AudioPlaying` protocol (`start(file:)`, `setVolume`, `fadeOutAndStop`, `isPlaying`) so `BedsideSession` tests assert volume values over a scripted clock.

### Pattern 9: Detecting the ring and stopping it
**RingTracker (BirdiCore):** `LiveAlarmState` is `scheduled | alerting | other` [VERIFIED: Packages/BirdiCore/Sources/BirdiCore/Reconcile.swift:4-8, quoted: `case scheduled`, `case alerting`, `case other`]. For a set of target AlarmKit IDs it emits `.began(id)` on the first snapshot where the state is `.alerting`, and `.ended(id)` when a previously alerting ID is no longer `.alerting` (including absent). Also emit `.ended` for an ID absent from a snapshot taken after T0 that was never seen alerting (stopped before the app saw it). This satisfies D-12 (stopped from banner or Lock Screen). Note the stream replays the current set on subscription, so a Birdi launch while an alarm is already alerting correctly yields `.began` and opens the Active Alarm view [VERIFIED: AlarmEventRecorder doc comment "that list replays on every launch"].
**Which IDs are targets:** map from `scheduler.scheduledEntries()` (`ScheduledOccurrence { alarmKitID, occurrence }`) [VERIFIED: Resync.swift:23-31]. Primary occurrences are targets for Bedside and ACT-04; ignore IDs in `labRegistry.ids` so an AlarmKit Lab alarm never opens the Active Alarm view. A Wake-Up Check follow-up alarm that rings in the foreground should also show the Active Alarm view (Open Question 4).
**Stop:** `AlarmManager.stop(id:)`: "If the alarm is a one-shot, meaning it doesn't have a repeating schedule, then the system deletes the alarm." [CITED: developer.apple.com/documentation/alarmkit/alarmmanager/stop(id:)]. All Birdi alarms are `.fixed` one-shots. One forum thread titled "Stopping a non-repeating alarm does not cancel it" reports otherwise (could not be fetched, 429) so after `stop` the existing resync path (reconcile -> `WakeRecord`) must still run, and the code should not rely on the alarm vanishing instantly. Add `func stop(id: UUID) async` to `AlarmEngine` (`try? AlarmManager.shared.stop(id:)`; the Fake removes the alarm and emits).
**Single subscription:** `AlarmKitEngine.liveAlarmChanges()` makes a new `alarmUpdates` iteration per call. Whether multiple concurrent iterations are supported is undocumented (searched, nothing found) `[ASSUMED]`; avoid the question by fanning out inside `AlarmScheduler` (make `liveObserver` an array) rather than subscribing twice.

### Pattern 10: One root cover, two routes
Mirror `WakeUpPromptCover`: a `ViewModifier` on the `WindowGroup` content in `BirdiApp`, `.fullScreenCover(item: $coordinator.route)`. Switching `bedside -> activeAlarm` by assigning a new item to the same cover avoids a dismiss-then-present race. Inside `BedsideView`: `.statusBarHidden(true)`, `.persistentSystemOverlays(.hidden)` and `.defersSystemGestures(on: .bottom)` (so a bottom-edge swipe-up exits Bedside instead of sending Birdi Home on the first swipe; all three iOS 16+ SwiftUI modifiers, `[ASSUMED]`: the `defersSystemGestures` doc page fetch returned 404). Gesture: `onTapGesture` (peek) plus `DragGesture(minimumDistance: 40)` upward-only (exit). Provide an `accessibilityAction(named: "Exit Bedside Mode")` and an accessible "Reveal I'm Up" action so VoiceOver users are not stuck behind a black screen.
Clock: `Text(date, format: .dateTime.hour().minute())` (hours and minutes only, follows the 12/24 hour setting), deep red such as `Color(red: 0.55, green: 0.05, blue: 0.03)` at a very low opacity, `.font(.system(size: 96, weight: .thin, design: .rounded))` `[ASSUMED]` look values (Claude's discretion, D-05). Peek: opacity up for 5 s, show alarm time and "Swipe up to exit" (D-06), fade back over 1 s.

### Pattern 11: Settings and credits
- SET-02: a `Section("Bedside Mode")` in `SettingsView` with three short paragraphs (D-20): the phone stays unlocked while Bedside Mode is on; Guided Access tip (Settings > Accessibility > Guided Access, then triple-click the side button inside Birdi to keep it on screen) `[ASSUMED]` exact iOS menu path, verify on the device before shipping the copy; keep the phone uncovered on the nightstand so it does not overheat. No em dashes (guard 3, POL-03).
- SET-03: `Settings > About > Acknowledgements` is a `List(catalog.sounds.filter { $0.kind == .tone || $0.kind == .loop })` showing `title`, `author`, `sourceURL` as a `Link` (skip links for `generated:` URLs) and a human license name (map `CC0-1.0`, `CC-BY-4.0`, `CC-BY-3.0`). Hide `spike` entries (AlarmKit Lab only). Add one footnote: "Sounds were trimmed, looped and converted for Birdi." because CC BY requires indicating changes `[ASSUMED]` (legal reading of CC BY 4.0 section 3(a)(1)(B); confirm wording).
- D-22: replace the two strings in `BedsideModeCopy` with plain statements that sunrise and the pre-alarm sound play only while Bedside Mode is on; keep "Your alarm tone rings either way."

### Anti-Patterns to Avoid
- **Accumulating ramp state with timers** (brightness += step): breaks after any pause or call. Always recompute from `now` and the fire date.
- **Restoring brightness only in the in-app exit path:** Apple says the change outlives the app (D4).
- **Calling `UIScreen.main`:** deprecated; add a guard to `scripts/check_guards.sh` rejecting `UIScreen.main` in `Birdi/`.
- **Subscribing to `alarmUpdates` a second time** instead of fanning out.
- **Presenting a second `fullScreenCover` for Active Alarm** while Bedside is open (SwiftUI shows one cover per presenter).
- **Playing or ramping outside Bedside Mode** (DEC-03): `AudioEngine` and `SunriseEngine` are created only by `BedsideSession` and torn down on exit; no singletons.
- **Replacing or suppressing AlarmKit's ring** (D-10): never call `stop`/`cancel` except from Slide to Wake or I'm Up.
- **Adding `UIBackgroundModes: audio`** to "keep it playing when locked": not requested, DEC-03, extra App Review surface (Open Question 3).

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Looping playback and volume ramp | Custom audio render loop | `AVAudioPlayer` `numberOfLoops = -1` + `volume` per tick | Handles decoding, looping, output volume relation |
| Phone-call detection | CallKit / CTCallCenter | `AVAudioSession.interruptionNotification` | No permission, exactly the signal Apple documents |
| Battery state | polling IOKit | `UIDevice` battery monitoring + notifications | Public API |
| CAF tone writing | New writer / ffmpeg CAF muxer | Existing `caf_bytes()` in `scripts/generate_tones.py` | That exact byte layout already rang on the device (big-endian and little-endian) [VERIFIED: 01-SPIKE.md rows 1] |
| Seamless loops | Hand-tuned zero-crossing edits | Equal-power crossfade of the tail into the head (ffmpeg graph below) | Standard technique, verified to run here |
| Manifest license checking | Another checker | Extend `scripts/check_sounds.py` | Fail-closed allow-list already exists |
| Kelvin color | Lookup table from memory | The formula in Pattern 2 with its tests | Small, deterministic, Linux-tested |

**Key insight:** the risky part of this phase is not any one API, it is the lifecycle (many exit paths, one restore) and time (calls, background trips, late entry). Pure functions of `now` plus a single exit funnel remove most of that risk.

## Runtime State Inventory

Not a rename/refactor/migration phase. One adjacent note: the new UserDefaults key `birdi.bedside.savedBrightness` is runtime state introduced by this phase and must be cleared on every exit and recovered on launch (Pattern 4). Existing stored alarms are untouched (no schema change: `SunriseConfig` and `AudioConfig` already hold every field Phase 2 reads).

## Common Pitfalls

### Pitfall 1: Brightness stuck at the ramp value after leaving the app
**What goes wrong:** the screen stays at 0.0 (or 1.0) after a crash, a swipe to the app switcher, or a call.
**Why:** Apple: brightness changes "remain in effect until the person locks their device, even if the person closes your app" [CITED: UIScreen.brightness doc].
**How to avoid:** single exit funnel; restore on scene `.background` (and `.inactive` after a 2 s grace so Control Center pulls do not exit Bedside); persist the saved value at entry and restore a stale value at launch; on foreground re-entry mid-session re-apply the frame for `now`.
**Warning signs:** after a force quit in a test, brightness not back at the value saved.

### Pitfall 2: Reading `brightness` returns the auto-adjusted value, not the Settings slider
**What goes wrong:** with Auto-Brightness on, "restore exactly" restores whatever the sensor had reached at entry, and writing it can pin the level.
**How to avoid:** accept this as the contract of D-08 (save the value at entry, restore it); verify on device that after exit Auto-Brightness resumes normal behavior (Apple says the system restores the Settings value on next unlock). `[ASSUMED]` precise interaction; add to the device checklist.

### Pitfall 3: Auto-Brightness fights the ramp
**What goes wrong:** the ambient sensor nudges brightness during the ramp.
**How to avoid:** re-set brightness every 1 s tick (D-09/SUN-02), comparing to the target and writing only on difference; do not rely on `brightnessDidChangeNotification` (forum reports it misbehaving on iOS 16) [CITED: developer.apple.com/forums/thread/716797, title only].

### Pitfall 4: Home-indicator swipe sends Birdi to the background
**What goes wrong:** "swipe up to exit" from the bottom edge triggers the system Home gesture, so the sunrise stops and audio goes silent.
**How to avoid:** `.defersSystemGestures(on: .bottom)` and `.persistentSystemOverlays(.hidden)`; start the exit drag anywhere above the edge; treat the scene going to `.background` as an exit (restores brightness, stops audio).

### Pitfall 5: A black screen with no accessible escape
**What goes wrong:** VoiceOver and Switch Control users cannot find the exit or I'm Up.
**How to avoid:** `accessibilityAction` for exit and for reveal-I'm-Up; the clock element carries an accessibility label of the time; reduce motion should not stop the drift but should shorten it to a crossfade.

### Pitfall 6: Two full-screen covers fighting (Bedside vs "Are you up?")
**What goes wrong:** `WakeUpPromptCover` presents at the root when its window opens (at the alarm's ring time), exactly when Bedside hands off to the Active Alarm view.
**Why:** `WakeUpPromptCoordinator.isPresentable` is `current != nil && !homeSheetIsOpen` and `homeSheetIsOpen` is written by `AlarmsHomeView`'s `onChange` [VERIFIED: WakeUpPromptCoordinator.swift and AlarmsHomeView.swift]; reusing `setHomeSheetOpen` from the new coordinator would be overwritten by that `onChange`.
**How to avoid:** add a separate `setCoverBlocked(_:)` flag on `WakeUpPromptCoordinator` (included in `isPresentable`), set by `BedsideCoordinator` whenever `route != nil`; add a coordinator test.

### Pitfall 7: Battery threshold off-by-one
`Float` 0.15 is not exactly 0.15 as a `Double`. Compare integer percent (Pattern 5) and test levels 0.14, 0.15, 0.1501, 0.149999.

### Pitfall 8: AAC loop gap or click
**What goes wrong:** an audible dropout every 1 to 3 minutes. **Why:** loop point mismatch or encoder priming. **How to avoid:** crossfade the tail into the head so the end-to-start join is continuous, encode with `-movflags +faststart` (the test file below came out exactly 60.000000 s with `start_time=0`), then confirm by ear on the device with the loop length shortened in a debug build. If `AVAudioPlayer` still gaps, switch to the `AVAudioEngine` buffer-loop alternative. `[ASSUMED]` that AVAudioPlayer honors the MP4 edit list for gapless looping.

### Pitfall 9: AlarmKit sound overlaps the loop at T0
D-14's 1 s fade handles the normal case. The alert may arrive up to about 1 s late [VERIFIED: 01-SPIKE.md], so start the fade at T0 itself (not on `.began`), and let `.began` only switch the screen route.

### Pitfall 10: Tone files from real recordings break AlarmKit
Keep `named()` with the extension, length at most 25 s (the spike saw the 20 s file loop past 30 s and no cut-off; a 45 s file was only observed to 10 s) and CAF PCM written with the repo writer. Re-run a TestFlight ring test for every replaced tone (Phase 1 only proved the generated ones and `crisp_chime.caf` by name).

### Pitfall 11: Spike entries and the 4-tone assertion
`AppBundleTests.testEveryToneInTheManifestResolvesInTheBundle` asserts `catalog.tones.count == 4` [VERIFIED: BirdiTests/AppBundleTests.swift]. Loops are `kind: loop`, so they do not change that count, but a new test must assert exactly the six SND-01 loop ids resolve as `.m4a` in the bundle.

### Pitfall 12: Time zone or manual clock change during Bedside
`scheduler.now()` and the fire date are absolute `Date`s, so the ramp is unaffected by a zone change; but the displayed clock should use the current calendar zone. If a resync moves or cancels the target occurrence while Bedside is open, `BedsideSession` should exit (target no longer in `scheduledEntries()`), not ramp toward a dead alarm.

## Code Examples

### Loop production (verified on this host with ffmpeg 9.0.2)
Make a seamless loop of length `L` seconds from a longer source starting at `S`, crossfading `X` seconds, and encode AAC. Ran with a 70 s pink-noise source, `L=60`, `X=4`; ffprobe reported `codec_name=aac`, `sample_rate=44100`, `channels=2`, `duration=60.000000`, 733 KB [VERIFIED: command run in this session].
```bash
S=0; L=60; X=4   # seconds; source must be at least S+L+X long
ffmpeg -y -i source.wav -filter_complex \
 "[0:a]atrim=start=$S:end=$((S+L+X)),asetpts=PTS-STARTPTS,asplit=3[a1][a2][a3];
  [a1]atrim=start=$X:end=$L,asetpts=PTS-STARTPTS[mid];
  [a2]atrim=start=$L:end=$((L+X)),asetpts=PTS-STARTPTS[tail];
  [a3]atrim=start=0:end=$X,asetpts=PTS-STARTPTS[head];
  [tail][head]acrossfade=d=$X:c1=qsin:c2=qsin[xf];
  [mid][xf]concat=n=2:v=0:a=1[out]" \
 -map "[out]" -c:a aac -b:a 96k -ar 44100 -movflags +faststart gentle_birds.m4a
ffprobe -v error -show_entries format=duration:stream=codec_name,channels gentle_birds.m4a
```
Join logic: output = `source[X:L]` followed by `crossfade(source[L:L+X] -> source[0:X])`, so the last output sample is followed (on wrap) by the sample that originally followed it. Check the 1 to 3 minute length in a script test (`ffprobe` duration between 60 and 180). Use `-ac 1` if a stereo recording is noisy or to save size.

### BirdiCore tests to write first (Swift Testing)
```swift
@Test func rampReachesFullExactlyAtAlarmTime() {
    #expect(SunriseCurve.eased(0) == 0)
    #expect(SunriseCurve.eased(1) == 1)
    #expect(SunriseCurve.eased(1.0 / 3.0) < 0.05)
}
@Test func batteryExitsOnlyBelowFifteenWhileUnplugged() {
    #expect(BatteryGuard.shouldExit(level: 0.14, isUnplugged: true))
    #expect(!BatteryGuard.shouldExit(level: 0.15, isUnplugged: true))
    #expect(!BatteryGuard.shouldExit(level: 0.05, isUnplugged: false))
    #expect(!BatteryGuard.shouldExit(level: -1, isUnplugged: true))
}
```

### Engine stop (AlarmKit)
```swift
// Source: developer.apple.com/documentation/alarmkit/alarmmanager/stop(id:)
func stop(id: UUID) async { try? AlarmManager.shared.stop(id: id) }
```

## Sound Sourcing (SND-01, D-17, D-18)

**Process the plan should follow:** (1) user listens to the 4 generated tones and keeps any (D-18); (2) user listens to shortlist candidates for each of the 6 loops (and any replaced tones) and approves; (3) Claude trims, loops, encodes, writes `sounds.json`; (4) CI check and TestFlight ring test.

**Tooling reality:** Freesound pages and filtered search pages are readable by the fetch tool; the page text carries the license, author, exact duration and format. Original WAVs need a logged-in Freesound account to download, so a plan task must have the user (or the user's account) download the approved originals into a scratch folder; do not transcode lossy previews. `[ASSUMED]` that preview files are lossy MP3/OGG.

**Seven candidates whose Freesound page was opened this session (license line read from the page):**

| Target | Title / Author | URL | License (from page) | Duration, format |
|--------|----------------|-----|---------------------|------------------|
| gentle_birds | Dawn Chorus Birdsong / squashy555 | https://freesound.org/people/squashy555/sounds/573080/ | Creative Commons 0 | 8:51, WAV 44.1 kHz 16-bit stereo (spring dawn chorus: robins, goldfinches, song thrushes) |
| gentle_birds (alt) | suburban dawn chorus / naturenotesuk | https://freesound.org/people/naturenotesuk/sounds/803465/ | Attribution 4.0 (CC BY 4.0) | 8:41, WAV |
| soft_rain | Gentle Rain on Leaves with Soft Wind and Suburban Ambience / Garuda1982 | https://freesound.org/people/Garuda1982/sounds/757276/ | Creative Commons 0 | 19:00, WAV 48 kHz 24-bit stereo (suburban ambience may need a clean section) |
| soft_rain (alt) | Rain sound effect - Gentle rain on window / Legnalegna55 | https://freesound.org/people/Legnalegna55/sounds/553390/ | Creative Commons 0 | 2:08, MP3 128 kbps (lossy source, weaker) |
| ocean_waves | Ocean_coast_04_092025_0659AM / YevgVerh | https://freesound.org/people/YevgVerh/sounds/827530/ | Creative Commons 0 | 3:01, WAV 48 kHz 16-bit stereo (light waves, Outer Banks beach) |
| forest_stream | stream2.wav / gluckose | https://freesound.org/people/gluckose/sounds/333987/ | Creative Commons 0 | 2:36, WAV 44.1 kHz 16-bit stereo (small woodland brook, two Rode NT5) |
| morning_forest | Forest Ambience 1.wav / Fester993 | https://freesound.org/people/Fester993/sounds/564436/ | Creative Commons 0 | 3:01, WAV 48 kHz 24-bit stereo (summer forest, Monte Gelato) |
| light_wind | forest_ambience_steady_breeze_summer_sweden_leaves_light_wind_distant_highway_loop_m10 / johanwestling | https://freesound.org/people/johanwestling/sounds/460178/ | Creative Commons 0 | 1:43, WAV 48 kHz 16-bit stereo (leaves, distant birds, faint traffic; check the highway hum by ear) |
| soft_bell (tone) | Bell rings timidly / Fenodyrie | https://freesound.org/people/Fenodyrie/sounds/583947/ | Creative Commons 0 | 0:11, WAV 48 kHz 24-bit (bronze bell, three chimes) |
| soft_bell / crisp_chime (tone) | ambientBell.wav / Divinux | https://freesound.org/people/Divinux/sounds/198416/ | Creative Commons 0 | 0:20, WAV 44.1 kHz 16-bit (gentle bell chime that fades away) |

No candidate was found for `bright_birdsong` or `rising_tone` (searches returned zero or non-matching hits); for those, keeping the generated tones is the low-effort path under D-18, or the planner schedules another search pass. Re-read each license line on the page when the user downloads the original, and set the manifest `sourceURL` to that page URL. The user is the final listener (D-17).

**Manifest rules:** `license` must be exactly one of `CC0-1.0`, `CC-BY-4.0`, `CC-BY-3.0` [VERIFIED: scripts/check_sounds.py:22 `ALLOWED_LICENSES = ("CC0-1.0", "CC-BY-4.0", "CC-BY-3.0")`]; CC BY-SA, NC and ND fail closed. `kind` for loops is `loop` [VERIFIED: SoundCatalog.swift:6-10 `case tone`, `case loop`, `case spike`; check_sounds.py:23 `ALLOWED_KINDS = ("tone", "loop", "spike")`]; the loop ids are [VERIFIED: SoundCatalog.swift:109 `public static let ids = ["gentle_birds", "soft_rain", "ocean_waves", "forest_stream", "morning_forest", "light_wind"]`]. Tone ids today: `crisp_chime`, `bright_birdsong`, `soft_bell`, `rising_tone` [VERIFIED: sounds.json]. `author` and `sourceURL` must be non-empty and `sourceURL` must start with `https://` or `generated:` [VERIFIED: check_sounds.py check_entry].

**`check_sounds.py` gaps to close in this phase (Python unittest first):** it permits `.caf` or `.m4a` for any non-spike kind [VERIFIED: check_sounds.py:25 `LISTED_EXTENSIONS = (".caf", ".m4a")`], so a `tone` could be an `.m4a` or a `loop` a `.caf`. Add: `kind: tone` must end `.caf`; `kind: loop` must end `.m4a`; and a "final library" rule that the six SND-01 loop ids exist as `loop` and the four tone ids as `tone`.

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `UIScreen.main.brightness` | Screen from the window scene | `UIScreen.main` deprecated iOS 16 | Use the scene screen; the blueprint's `UIScreen.main` sketch is stale |
| `AVAudioSession.interruptionNotification` | `didBecomeInactive` + `resumptionRecommendation` | iOS 27 | Needs Xcode 27 SDK; adopt later (D2) |
| `.playback` as the audio-app default | `.playAndRecord` + `.defaultToSpeaker` when speaker routing must be forced | long-standing | Required for AUD-02's intent (D1) |

**Deprecated/outdated:** blueprint line "Captures `UIScreen.main.brightness`" (docs/BIRDI_BLUEPRINT.md:185) and the `.playback` + speaker-override wording (blueprint line 186).

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | `.playAndRecord` + `.defaultToSpeaker` with no Bluetooth options keeps output off idle Bluetooth earbuds and does not prompt for microphone permission | Decision D1, Pattern 8 | AUD-02 unmet; fallback to `.playback` + warning |
| A2 | The user will accept changing AUD-02/D-15 wording from `.playback` to `.playAndRecord` | Decision D1 | Plan must be re-scoped |
| A3 | Multiple concurrent `alarmUpdates` iterations may not be supported (design avoids it) | Pattern 9 | None if fan-out is built |
| A4 | `AVAudioPlayer` loops the encoded `.m4a` without an audible gap | Pitfall 8 | Switch to `AVAudioEngine` buffer loop |
| A5 | Kelvin formula constants match the original post (cross-checked at 2500 K only) | Pattern 2 | Slightly off color; fix with a colorimetric test |
| A6 | `defersSystemGestures(on:)`, `persistentSystemOverlays(_:)`, `statusBarHidden` behave as described on iOS 26/27 | Pattern 10 | Swipe-up may background the app; device check |
| A7 | `AVAudioSession.outputVolume` is readable for the entry warning | Pattern 7 | Volume warning shows wrongly; read after activation |
| A8 | Wired headphone unplug pauses the player and needs a manual replay | Pattern 8 | Silence after unplug; harmless extra `play()` |
| A9 | Guided Access menu path wording (Settings > Accessibility > Guided Access, triple-click side button) | Pattern 11 | Wrong Settings copy; verify on device |
| A10 | CC BY requires a "changes were made" note in the credits | Pattern 11 | Missing attribution wording |
| A11 | Pixel color amplitude lead-in so the first ramp frame is true black | Pattern 2 | Visible step at window start; tune on device |
| A12 | iOS may not report the target stopped via `alarmUpdates` instantly after `stop(id:)` for one-shots (forum report) | Pattern 9 | Handled by existing reconcile/resync path |
| A13 | Freesound originals need login; previews are lossy | Sound Sourcing | Plan needs a user download step |
| A14 | Audio window when sunrise is off equals the 30 minute I'm Up window (D5) | Decision D5 | User may prefer no audio when sunrise is off |
| A15 | Low-volume threshold `< 0.05` | Pattern 7 | Cosmetic |

## Open Questions (RESOLVED)

1. **AUD-02 wording (D1).** What we know: `.playback` + speaker override is undocumented. Unclear: how Bluetooth earbuds behave on the user's iOS 27.2.1 phone with `.playAndRecord`. Recommendation: plan a device checkpoint plus the fallback; ask the user to approve the requirement edit. RESOLVED: the user approved `.playAndRecord` with `.defaultToSpeaker`, see D1 in "User Decisions on Research Findings (2026-12-20)" below. With earbuds in their case the sound came from the speaker (02-UAT.md test 14).
2. **Audio when sunrise is off (D5).** Recommendation: 30 minute window; confirm. RESOLVED: 30 minutes, see D5 in "User Decisions on Research Findings (2026-12-20)" below.
3. **Audio background mode.** If the phone locks (side button) in Bedside Mode, audio stops and the sunrise cannot run; the Settings copy covers it (D-20). Adding `UIBackgroundModes: audio` would keep audio but conflicts with the intent of DEC-03 and adds App Review surface. Recommendation: do not add in Phase 2; log as a deferred idea. RESOLVED: not added, accepted as recommended in "User Decisions on Research Findings (2026-12-20)" below. Guard 14 enforces it.
4. **Wake-Up Check follow-up alarm ringing in the foreground.** Show the Active Alarm view too? Recommendation: yes for any Birdi-scheduled alerting alarm (primary or check), titled with the alarm label; Phase 3 refines. RESOLVED: yes, accepted as recommended in "User Decisions on Research Findings (2026-12-20)" below.
5. **Entry below 15% battery unplugged.** Recommendation: refuse entry with the paused message rather than enter and exit instantly. RESOLVED: entry is refused, accepted as recommended in "User Decisions on Research Findings (2026-12-20)" below.
6. **Active Alarm view on iPad / landscape.** iPad supports all orientations [VERIFIED: project.yml UISupportedInterfaceOrientations~ipad]; the view should be a `ScrollView`-safe layout like `WakeUpPromptView`. RESOLVED: a `ScrollView` with the content capped at 480pt, set in the approved 02-UI-SPEC.md section 5 and built in 02-08.
7. **TestFlight device checklist** (nothing here can be proven on Linux or the simulator): Bluetooth routing, loop seam, brightness restore after force quit, call interruption and resume, alarm ring over a playing loop, swipe-up gesture vs home indicator, Auto-Brightness fight, Guided Access copy, replaced-tone ring test. RESOLVED: this is a checklist, not a question. The device checks went into the plan summaries, and their results are in 02-UAT.md. Two items have no result there and are still to be checked on a phone: brightness restore after a force quit (02-01-SUMMARY.md) and the Guided Access wording (02-02-SUMMARY.md).

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| ffmpeg (aac, libfdk_aac, caf, ipod/mp4, pcm) | Loop and tone processing | yes | 9.0.2 | none needed |
| python3 | `check_sounds.py`, tone writer, script tests | yes | 3.15.2 | none |
| podman | `scripts/swift-test-core.sh` (BirdiCore tests on Linux, swift:6.2 image) | yes | not queried | native `swift` is absent on this host |
| swift (native) | BirdiCore tests | no | none | podman image (existing script) |
| sox, afconvert, lame, opusenc | alternative encoders | no | none | not needed; ffmpeg covers it |
| Xcode 26 on macOS CI | iOS build and app tests | via GitHub Actions `macos-26` [VERIFIED: ci-macos.yml] | Xcode 26.x | none (no local Mac, DEC-04) |
| TestFlight + iPhone17,1 on iOS 27.2.1 | all device checks | yes (per Phase 1 spike) | iOS 27.2.1 | none |
| Freesound account (user) | download originals | unknown | n/a | user supplies files |
| Network from this agent to freesound.org pages | candidate verification | yes (pages fetched) | n/a | n/a |

**Missing dependencies with no fallback:** none for planning. Device-only proofs require TestFlight builds.
**Missing with fallback:** native Swift (use podman script).

## Validation Architecture

`.planning/config.json` does not exist in this repo (checked); `nyquist_validation` is therefore treated as enabled.

### Test Framework
| Property | Value |
|----------|-------|
| Framework | Swift Testing on Swift 6.2 (BirdiCore, Linux); XCTest in `BirdiTests` (macOS CI); Python `unittest` for scripts |
| Config file | `Packages/BirdiCore/Package.swift`; `project.yml` scheme `Birdi` (tests: `BirdiTests`); `scripts/test_*.py` |
| Quick run command | `bash scripts/swift-test-core.sh` (and `python3 -m unittest discover -s scripts -p 'test_*.py'` when `scripts/` changes) |
| Full suite command | quick run + `python3 scripts/check_sounds.py && bash scripts/check_guards.sh`, then macOS CI `xcodebuild test -scheme Birdi` via GitHub Actions |

### Phase Requirements to Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|--------------|
| SUN-01 | Ramp 0..1, 1800K..5500K, exact endpoints, monotone | unit (BirdiCore) | `bash scripts/swift-test-core.sh --filter SunriseCurveTests` | Wave 0 |
| SUN-01 | Kelvin RGB values at 1800/4000/5500 K | unit | same, `KelvinRGBTests` | Wave 0 |
| BED-03 | Battery rule boundaries (0.14, 0.15, unplugged/plugged/unknown) | unit | `--filter BatteryGuardTests` | Wave 0 |
| BED-04 | Drift deterministic, bounded, changes each minute | unit | `--filter ClockDriftTests` | Wave 0 |
| AUD-01 | Level = max x eased, 0 at start, max at T0, fade-out in 1 s, soft start | unit | `--filter AudioLevelTests` | Wave 0 |
| SUN-02, BED-02 | Tick re-applies brightness; every exit path restores exactly and re-enables auto-lock; stale saved value recovered at launch | XCTest with `FakeScreen` and fake clock | `xcodebuild test -only-testing:BirdiTests/BedsideSessionTests` (CI) | Wave 0 |
| SUN-03 | Light service receives one `apply` per 10-15 s plus a final one; NoOp never throws | Swift Testing in BirdiShared + XCTest | CI | Wave 0 |
| AUD-01, AUD-03 | Audio starts at window start, none outside Bedside, pause on interruption, resume only if `now < T0`, watchdog retry, never after T0 | XCTest with `FakeAudio` | CI | Wave 0 |
| AUD-02 | Route policy chooses speaker vs none from route port types | unit on pure route function; real routing is device-only | CI + TestFlight | Wave 0 |
| ACT-04 | RingTracker began/ended; Active Alarm shown on `.alerting`; replay at launch; stopped-from-banner exits Bedside | unit (BirdiCore) + XCTest coordinator | `--filter RingTrackerTests`, CI | Wave 0 |
| ACT-04 | Slide to Wake calls `engine.stop` then lets reconcile record the `WakeRecord` | XCTest with `FakeAlarmEngine` | CI | Wave 0 |
| BED-01, BED-03 | Entry gates (unplugged warning, volume warning, <15% refusal), prompt cover blocked while route != nil | XCTest | CI | Wave 0 |
| SND-01 | Six loop ids listed as `.m4a` loops, four tones `.caf`, ids resolve in the app bundle, durations 60-180 s | Python unittest + XCTest bundle test | `python3 scripts/check_sounds.py`, CI | Wave 0 |
| SET-02, SET-03, D-22 | Acknowledgements generated from `sounds.json` (every non-spike sound, no `generated:` link), copy has no em dash | XCTest + guard | CI + `check_guards.sh` | Wave 0 |
| BED-01 (look), AUD-02 (Bluetooth), loop seam, brightness restore after force quit, call resume | Manual device | TestFlight checklist | n/a | manual-only (cannot run without a phone) |

### Sampling Rate
- **Per task commit:** `bash scripts/swift-test-core.sh` (about 90 s), plus script tests when `scripts/` changes
- **Per wave merge:** full suite incl. a green macOS CI run
- **Phase gate:** full suite green, a TestFlight build installed, device checklist (Open Question 7) recorded before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] `Packages/BirdiCore/Tests/BirdiCoreTests/{SunriseCurveTests,KelvinRGBTests,WakeWindowTests,AudioLevelTests,BatteryGuardTests,ClockDriftTests,RingTrackerTests}.swift`
- [ ] `BirdiTests/{BedsideSessionTests,BedsideCoordinatorTests,AudioEngineTests,SunriseEngineTests,AcknowledgementsTests}.swift` plus fakes (`FakeScreen`, `FakeAudio`, `FakeBattery`)
- [ ] `scripts/test_check_sounds.py` cases for loop `.m4a` / tone `.caf` / final-library rule
- [ ] `ServiceStubTests.swift` update for `LightControlService.apply`
- [ ] Guard in `scripts/check_guards.sh`: no `UIScreen.main` in `Birdi/`
- No framework install needed.

## Security Domain

`security_enforcement` is not set to false anywhere (no config), so it is treated as enabled. This phase adds no network access, accounts, secrets or storage of personal data.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | none |
| V3 Session Management | no | none |
| V4 Access Control | no | AlarmKit IDs are never taken from external input (existing rule in the notification delegate) |
| V5 Input Validation | yes (small) | Manifest and file names come only from `sounds.json`; `alarmToneFileName` already rejects names with `/` [VERIFIED: SoundCatalog.swift]; new loop lookup must apply the same bare-file-name rule |
| V6 Cryptography | no | none |
| V12 Files / V14 Config | yes (small) | `check_sounds.py` fails closed; Acknowledgements opens only `https://` source URLs |

### Known Threat Patterns

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Path traversal through a manifest file name | Tampering | Bare-file-name check for loop files too (reuse the `alarmToneFileName` rule), plus the CI check |
| Non-allow-listed license shipped (NC/ND/SA) | Repudiation / legal | Exact allow-list in `check_sounds.py` (fail closed) |
| Unsafe link scheme in credits | Spoofing | Only render `Link` for `https://` URLs; `generated:` shows plain text |
| Phone left unlocked in Bedside Mode | Information disclosure | Copy in Settings (SET-02, D-20), Guided Access tip; Bedside shows no alarm content beyond time and alarm time |
| Accidentally stopping the real alarm path | Denial of service (of the alarm) | Only Slide to Wake / I'm Up call `stop`/`cancel`; AlarmKit stays the source of truth (D-10) |

## Project Constraints (from CLAUDE.md)

No project `CLAUDE.md` exists in `/home/darsh/Documents/birdi` (checked). The user's global `~/.claude/CLAUDE.md` only concerns creating personal skills and does not apply. The enforced project rules come from `scripts/check_guards.sh` and CI, and apply to this phase:
- BirdiCore imports only Foundation (guard 1): the new BirdiCore files must not import UIKit, AVFoundation or SwiftUI.
- No networking or analytics code (guard 2).
- No em dash in Swift sources (guard 3), and POL-03 copy rule (short plain English, no em dashes) for every new string.
- No AlarmKit relative/weekly schedules (guard 5); no hand-edited `.pbxproj` (guard 7).
- Notification-delegate methods must be completion-handler forms (guard 8): do not touch.
- Linux-authored, macOS-CI-verified: iOS-only code cannot be compiled locally; keep iOS code thin behind protocols.

## Sources

### Primary (HIGH confidence)
- developer.apple.com/documentation/avfaudio/avaudiosession/overrideoutputaudioport(_:) - speaker override documented for `playAndRecord`
- developer.apple.com/documentation/uikit/uiscreen/brightness - brightness persists until device lock; restore on next unlock
- developer.apple.com/documentation/alarmkit/alarmmanager/stop(id:) - one-shot is deleted on stop
- developer.apple.com/documentation/avfaudio/handling-audio-interruptions - iOS 27 life-cycle notifications, legacy `interruptionNotification`, `shouldResume`
- developer.apple.com/documentation/uikit/uidevice/batterylevel - -1.0 when monitoring is off
- developer.apple.com/documentation/uikit/uiapplication/isidletimerdisabled - reset when no longer needed
- developer.apple.com/documentation/uikit/uiscreen-deprecated-symbols (via search result) - `UIScreen.main` deprecated
- Repository files read this session: `02-CONTEXT.md`, `REQUIREMENTS.md`, `STATE.md`, `01-SPIKE.md`, `Configs.swift`, `SoundCatalog.swift`, `Reconcile.swift`, `Resync.swift`, `NextAlarm.swift`, `AlarmActions.swift`, `AlarmEngine.swift`, `AlarmKitEngine.swift`, `AlarmScheduler.swift`, `AlarmEventRecorder.swift`, `WakeUpPromptCoordinator.swift`, `WakeUpPromptView.swift`, `AppServices.swift`, `BirdiApp.swift`, `AlarmsHomeView.swift`, `NextAlarmCard.swift`, `SettingsView.swift`, `SunriseAudioSections.swift`, `LightControlService.swift`, `check_sounds.py`, `generate_tones.py`, `check_guards.sh`, `project.yml`, `.github/workflows/*.yml`, `AppBundleTests.swift`, `docs/BIRDI_BLUEPRINT.md`
- Freesound sound pages (license, author, duration, format read from page text): squashy555/573080, naturenotesuk/803465, Garuda1982/757276, YevgVerh/827530, gluckose/333987, Fester993/564436, johanwestling/460178, Fenodyrie/583947, Divinux/198416, Legnalegna55/553390
- Commands run on this host: `ffmpeg -version/-encoders/-muxers`, the loop pipeline, the Kelvin formula in Python

### Secondary (MEDIUM confidence)
- Apple Developer Forums threads (via search summaries): thread/5787 and /737904 (A2DP in `playAndRecord`), /719423 and /846130 (override and CallKit caveats), /796901 (stop of non-repeating alarm), /815064 (stop intent behavior), /716797 (`brightnessDidChangeNotification`)
- Search summary of Tanner Helland's color-temperature post and the `tempergb` crate's 2500 K sample (255, 159, 70); the post itself returned HTTP 403

### Tertiary (LOW confidence)
- Training knowledge for `defersSystemGestures`, `persistentSystemOverlays`, Guided Access menu path, CC BY change-notice reading, AAC gapless looping behavior (all in the Assumptions Log)

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH - only Apple system frameworks and existing in-repo seams
- Architecture: MEDIUM - sound, follows the existing coordinator/fake pattern, but the cover-coordination and AlarmKit fan-out depend on behavior to be checked on device
- Pitfalls: MEDIUM - brightness, interruption and routing facts are cited; loop gaplessness, Bluetooth routing and Auto-Brightness interaction are assumptions that need the device
- Sound sourcing: MEDIUM - licenses read from live pages; audio quality and loop suitability need the user's ears

**Research date:** 2026-12-20
**Valid until:** 2027-01-19 for stable facts (30 days); re-check iOS 27 audio-session guidance and Xcode version on CI if the CI image moves to Xcode 27

## User Decisions on Research Findings (2026-12-20)

- **D1 resolved:** use `.playAndRecord` with `.defaultToSpeaker`, no Bluetooth options. AUD-02 / D-15 wording is amended accordingly. TestFlight check with idle Bluetooth earbuds; fallback is `.playback` plus a warning on a Bluetooth route.
- **D5 resolved:** with sunrise off, pre-alarm audio uses the same window as the I'm Up button (30 minutes).
- **Accepted as recommended:** skip `UIBackgroundModes: audio` (log as deferred idea); a foreground Wake-Up Check follow-up alarm also opens the Active Alarm view; entry below 15% battery while unplugged is refused with the paused message.
- D2, D3, D4, D6 proceed as the researcher recommended.

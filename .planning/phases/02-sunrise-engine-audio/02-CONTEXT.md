# Phase 2: Sunrise Engine & Audio - Context

**Gathered:** 2026-12-20
**Status:** Ready for planning

<domain>
## Phase Boundary

The user can start Bedside Mode at night and wake to a screen sunrise and a gentle nature soundscape that finish exactly as the alarm rings, with the final sound library in place. Covers BED-01 to 04, SUN-01 to 03, AUD-01 to 03, ACT-04, SND-01, SET-02, SET-03. Screen sunrise and pre-alarm audio run only inside Bedside Mode (DEC-03). AlarmKit alarms stay the source of truth and Phase 2 must never block or delay them.

</domain>

<decisions>
## Implementation Decisions

Project-level decisions DEC-01 to DEC-14 in `.planning/PROJECT.md` and the Phase 1 decisions D-01 to D-08 apply and are not repeated (notably D-03: I'm Up opens at T minus the sunrise duration, or 30 min when sunrise is off).

### Sunrise look and ramp
- **D-01:** The sunrise is a full-screen warm wash: one flat color that warms from deep red-orange (1800K) to soft white (5500K) while brightness rises from 0% to 100%. No horizon or gradient shape in Phase 2.
- **D-02:** The ramp follows an eased curve: slow start, faster finish. It stays very dim for roughly the first third of the window and reaches 100% brightness and 5500K exactly at T=0. The curve is a pure function in BirdiCore so it can be unit tested on Linux.
- **D-03:** The I'm Up button is hidden during the sunrise. A tap on the screen reveals it. It stays low-contrast so it does not glare in the dark. I'm Up behaves as Phase 1 defined it (cancels that day's ring).

### Bedside screen and lifecycle
- **D-04:** Tapping Bedside Mode on the Next Alarm card enters at once, even when the alarm is many hours away. The screen is black with the dim clock until the sunrise window starts, then the sunrise and audio begin at T minus the sunrise duration.
- **D-05:** The Bedside clock is large digits, deep red, very dim, hours and minutes only (no seconds). It drifts a few pixels each minute for burn-in protection (BED-04). Exact size, weight and color are Claude's discretion within "very dim red, OLED friendly".
- **D-06:** Tap to peek makes the clock slightly brighter for 5 seconds and shows the alarm time and an exit hint, then fades back to black. Swipe up exits.
- **D-07:** Entering Bedside Mode while unplugged shows one warning with Continue and Cancel. Below 15% battery while unplugged, Bedside Mode exits automatically with "Bedside Mode paused to save battery. Your alarm is still set." (BED-03). No battery readout on the Bedside screen.
- **D-08:** Entering saves the current brightness and disables auto-lock. Every exit path (swipe up, low battery, alarm dismissed) restores the saved brightness exactly and re-enables auto-lock, with no minimum floor (BED-02).
- **D-09:** SunriseEngine re-applies the target brightness on a timer so iOS Auto-Brightness cannot undo the ramp (SUN-02). It sends throttled updates (10 to 15 s) to the injected `NoOpLightControlService`, and HomeKit light rows stay hidden or disabled in the editor (SUN-03).

### Alarm firing in the app
- **D-10:** At T=0 while Bedside Mode is open, the sunrise hands off to the full-screen Active Alarm view with Slide to Wake, and AlarmKit's own alert and tone ring as usual. Birdi never replaces or suppresses AlarmKit's ring (ACT-04 stands as written).
- **D-11:** Slide to Wake stops the alarm, exits Bedside Mode and restores brightness and auto-lock. Phase 3 will put Heavy Sleeper challenges in front of this step, so the view should leave room for that.
- **D-12:** Birdi detects the alarm firing through `alarmUpdates`. The same detection covers the case where the alarm is stopped from AlarmKit's own banner or Lock Screen: Birdi should still exit Bedside Mode and restore brightness.

### Pre-alarm audio feel
- **D-13:** The loop starts at the window start, silent, and fades in on the same eased curve as the brightness, reaching the alarm's `preAlarmMaxVolume` exactly at T=0. Light and sound wake the user together.
- **D-14:** At T=0 the loop is cut with a very short fade-out of about 1 second as AlarmKit starts ringing, so the two sounds do not overlap.
- **D-15:** Playback volume is the alarm's max volume scaled by the device's own volume. Birdi never changes system volume. Audio goes to the speaker unless wired headphones are connected (AUD-02, `.playback` session). If the device volume is at or near zero when Bedside Mode is entered, show a one-time warning on entry.
- **D-16 (amended 2026-12-24):** The pre-alarm loop keeps playing during a phone call when iOS allows it, on the output iOS gives it. When iOS refuses, it pauses and resumes only if the call ends before T=0 (AUD-03). It never plays over a ringing Birdi alarm. D-15's speaker rule does not apply during a call, so Birdi never moves a call to the speaker. No pre-alarm audio plays outside Bedside Mode (AUD-01).

### Sound library sourcing
- **D-17:** Claude finds candidate recordings in CC0 and CC BY sources (such as Freesound), and builds a shortlist per sound with title, author, source URL, license and link. The user approves by listening. Claude then trims, loops (seamless, 1 to 3 minutes for loops) and encodes the approved files and fills `sounds.json`. No NC or ND licenses.
- **D-18:** The 4 generated placeholder tones are kept or replaced per tone. The user listens to them first and keeps any that sound right (they stay CC0 from the generator). The rest are replaced by real recordings under the same IDs and file names, so no code change is needed. The 6 pre-alarm loops are all new `.m4a` files with the IDs in SND-01.
- **D-19:** AlarmKit tone constraints from the Phase 1 spike still apply: tone files keep their extension in `named()`, are 25 s or shorter, and the final tone format stays CAF. The CI license check must pass with the final manifest.

### Settings copy
- **D-20:** Settings gets a short Bedside Mode section with three short paragraphs: the phone stays unlocked in Bedside Mode, a brief Guided Access setup tip, and keep the phone uncovered on the nightstand (SET-02).
- **D-21:** Settings, then About, then Acknowledgements is generated from `sounds.json` and lists title, author, source URL and license for every sound (SET-03).
- **D-22:** The Alarm Editor's current Bedside copy ("arrives in a later update") must change to say plainly that sunrise and the pre-alarm sound play only while Bedside Mode is on (`BedsideModeCopy` in `SunriseAudioSections.swift`).

### Gap closure (decided 2026-12-22, after verification)
- **D-23 (amended 2026-12-24):** Whenever Birdi stops being active during Bedside Mode, with or without a call, it writes the old brightness at once and dims again when it is active. Only the brightness is written, so auto-lock is not disturbed. Control Center, Notification Center and a call banner therefore brighten the screen until they close, which the user accepted. If iOS does not accept the write, the brightness is restored the next time Birdi is active without Bedside Mode, and the saved value is kept until then (BED-02).
- **D-24:** A phone call never ends Bedside Mode, at any time of night, with or without pre-alarm sound. The user can minimize the call and stay in Bedside Mode. While a call is active, leaving Birdi suspends the session instead of ending it, and it resumes on return before the alarm time. No Home notice is needed for this.
- **D-25 (2026-12-26, replaces D4 and the call-only limit in D-24):** Leaving Birdi never ends Bedside Mode, call or no call. It suspends the session (brightness and auto-lock given back, sound held) and resumes it on return before the alarm time. Swipe up, inside Birdi, is how the user ends it.
- **D-25 (2026-12-24):** The Active Alarm shows on top of whatever is open in Birdi, in its own window above sheets, covers and alerts. Nothing underneath is closed, so unsaved edits stay.

### Claude's Discretion
- Exact clock typography, size and red value (D-05).
- Exact wording of the unplugged and low-volume warnings (D-07, D-15).
- Peek brightness level and fade timing (D-06).
- Internal structure of SunriseEngine and AudioEngine, and how Bedside Mode state is held.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Project and requirements
- `.planning/PROJECT.md` — DEC-01 to DEC-14, especially DEC-03 (Bedside Mode only), DEC-05 (sound list and licenses), DEC-07 (NoOp light service)
- `.planning/REQUIREMENTS.md` — BED-01 to 04, SUN-01 to 03, AUD-01 to 03, ACT-04, SND-01, SET-02, SET-03
- `.planning/ROADMAP.md` — Phase 2 goal and success criteria

### Phase 1 outputs
- `.planning/phases/01-core-alarm-engine-local-data/01-CONTEXT.md` — D-03 I'm Up window, D-05 defaults, D-06 placeholder tones
- `.planning/phases/01-core-alarm-engine-local-data/01-SPIKE.md` — AlarmKit tone format, length, `named()` extension and foreground banner findings
- `Birdi/Resources/Sounds/sounds.json` — current sound manifest and license data
- `scripts/generate_tones.py` — generator for the placeholder tones

### Code to extend
- `Birdi/Views/Editor/SunriseAudioSections.swift` — `BedsideModeCopy` and the Sunrise and Audio editor sections
- `Packages/BirdiCore/Sources/BirdiCore/Configs.swift` — `SunriseConfig`, audio config with `preAlarmSoundID` and `preAlarmMaxVolume`
- `Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift` — sound lookup

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `NextAlarmCard` / `NextAlarmCardModel`: the entry point for Bedside Mode.
- `SunriseConfig` and the audio config: durations (10, 15, 20, 30), `useScreenSunrise`, `preAlarmSoundID`, `preAlarmMaxVolume` already exist and are edited in the Alarm Editor.
- `PreAlarmLoop` ids and titles already drive the editor picker.
- `SoundCatalog` and `sounds.json` plus the CI license checker (fail-closed).
- `AlarmEventRecorder` and `AlarmKitEngine` already observe AlarmKit; `alarmUpdates` is the hook for ACT-04.
- `DeviceSettings.swift` is the likely home for brightness and auto-lock handling.
- `LightControlService` protocol with `NoOpLightControlService` (DEC-07).

### Established Patterns
- Pure, time-based logic lives in BirdiCore and is tested on Linux (`swift test`); the ramp curve and window math should follow that.
- The app is authored on Linux and built and tested on CI, so iOS-only code (brightness, AVAudioSession) needs device checking on TestFlight.
- Sound files carry extensions; `check_sounds.py` enforces manifest, license and file rules.

### Integration Points
- Next Alarm card -> Bedside Mode entry.
- `alarmUpdates` -> Active Alarm view and Bedside exit.
- Alarm Editor Sunrise and Audio sections -> copy change (D-22).
- Settings -> new Bedside Mode section and About / Acknowledgements.

</code_context>

<specifics>
## Specific Ideas

- The user liked the rising horizon gradient look and wants it considered later.
- The user's first answer to "alarm firing in the app" was the one kept: Active Alarm view appears and AlarmKit rings too. A follow-up note about relying on AlarmKit's alert alone was withdrawn at the user's request.

</specifics>

<deferred>
## Deferred Ideas

- Rising horizon gradient for the sunrise (glow rising from the bottom, darker sky above). The user wants it kept as a possible later upgrade to the full-screen wash. Candidate for Phase 6 (UX Curation & Polish).

</deferred>

---

*Phase: 2-Sunrise Engine & Audio*
*Context gathered: 2026-12-20*

# Requirements: Birdi

**Defined:** 2026-12-17
**Core Value:** The alarm rings at the right wall-clock time, every time. Sunrise, soundscapes, Watch taps and challenges layer on top of reliable AlarmKit alarms and must never block or delay them.

**Source:** Derived from `docs/BIRDI_BLUEPRINT.md` (v1.2) Phase 1-6 deliverables, screen map, permissions table, edge-case checklist and sound library. The blueprint has no PRD, so IDs were assigned during roadmap creation. Contracts behind each requirement live in `.planning/intel/constraints.md` (CON-xx) and `.planning/intel/decisions.md` (DEC-xx).

**Enrollment:** Requirements marked **[ENROLLMENT]** need an active Apple Developer Program account. Enrollment is active as of 2026-12-17, so the tag is a label, not a gate. Everything else in Phase 1 can be built and verified on Linux and in simulator CI.

## v1 Requirements

Requirements for the initial release. Each maps to exactly one roadmap phase.

### Foundation and Delivery

- [x] **FND-01**: Running `xcodegen generate` from `project.yml` produces an Xcode project containing the Birdi app, the BirdiWidgets extension and the local BirdiCore and BirdiShared packages, and no `.pbxproj` file is hand-edited or committed by hand (DEC-06)
- [x] **FND-02**: BirdiCore is pure Swift (Foundation only) and its unit tests pass under `swift test` on Linux
- [x] **FND-03**: On every push and pull request, GitHub Actions on a macOS runner generates the project, builds all targets for the simulator and runs the unit tests, and the run fails if any step fails
- [x] **FND-04**: `Birdi/Resources/Sounds/sounds.json` lists id, file, kind, title, author, sourceURL and license for every bundled sound (placeholder tones in Phase 1), and a CI check fails the build when any entry is NC or ND, a listed file is missing or a sound file is unlisted
- [x] **FND-05** **[ENROLLMENT]**: The Apple Developer Program enrollment is active, bundle IDs for Birdi, BirdiWidgets and BirdiWatch are registered, the App Store Connect app record exists, and the App Store Connect API key (.p8, key ID, issuer ID) is stored as GitHub Actions secrets
- [x] **FND-06** **[ENROLLMENT]**: On `main` or manual dispatch, a deploy workflow builds a signed archive using the API key, uploads it to TestFlight with build number equal to the GitHub run number, and the build installs on the user's iPhone
- [x] **FND-07** **[ENROLLMENT]**: A day-1 device spike on the TestFlight build confirms and records AlarmKit custom tone playback (file format, maximum length, bundle location) and the foreground banner behavior, so Phase 2 tone work is based on measured limits

### Data and Persistence

- [x] **DATA-01**: A `WakeAlarm` SwiftData model exists with the blueprint fields (id, label, hour, minute, repeatDays, isEnabled, skippedOccurrence, sunrise, audio, heavySleeper, wakeUpCheckEnabled, wakeUpCheckDelayMinutes), a default on every property, and no `@Attribute(.unique)`
- [x] **DATA-02**: A `WakeRecord` SwiftData model exists (id, alarmID, scheduledTime, dismissedTime, dismissedEarly, challengeCompleted, backupChainExhausted, wakeUpCheckPassed, briefingShown) with defaults on every property
- [x] **DATA-03**: `SunriseConfig`, `AudioConfig`, `HeavySleeperConfig` and `ChallengeType` are Codable with a custom `init(from:)` that uses `decodeIfPresent` for every field, so adding a field later never breaks stored alarms
- [x] **DATA-04**: The models are wrapped in `BirdiSchemaV1` (VersionedSchema) with a `SchemaMigrationPlan`, so a later schema version can migrate stored data
- [x] **DATA-05**: `LightControlService` and `WeatherProvider` protocols are defined in BirdiShared so Phase 5 can swap in real implementations without touching SunriseEngine or BriefingService (DEC-07)
- [x] **DATA-06**: `BirdiAlarmMetadata` conforms to AlarmKit's `AlarmMetadata` and carries the alarm label, sunrise time and challenge flag, so no App Group is needed in Phases 1-4 (DEC-09)

### Scheduling

- [x] **SCHED-01**: BirdiCore computes the next occurrence dates for one-time and repeating alarms using `Calendar.nextDate(after:matching:matchingPolicy: .nextTime, repeatedTimePolicy: .first)`, and Linux tests prove spring-forward (2:30 AM fires at 3:00 AM) and fall-back (fires once, on the first occurrence) behavior
- [x] **SCHED-02**: Each enabled alarm is materialized as individual `.fixed(Date)` AlarmKit alarms covering the next 14 days, and AlarmKit weekly repeat schedules are never used (DEC-01)
- [x] **SCHED-03**: `AlarmScheduler.resyncAll()` diffs desired versus scheduled occurrences and runs on app launch, app foreground, any alarm edit, `NSSystemTimeZoneDidChange` and `NSCalendarDayChanged`, so wall-clock times stay correct after a time zone change
- [x] **SCHED-04**: A daily `BGAppRefreshTask` tops up the 14-day window so alarms keep ringing when the app has not been opened for days
- [x] **SCHED-05**: A one-time alarm disables itself after it rings
- [x] **SCHED-06**: The mapping from each alarm to its scheduled AlarmKit IDs and fire dates (plus any active backup-chain and Wake-Up Check IDs) is stored locally per device in UserDefaults, so each device schedules independently (DEC-12)
- [x] **SCHED-07**: Birdi requests AlarmKit authorization just-in-time when the first alarm is saved (with `NSAlarmKitUsageDescription`), and if it is denied or revoked the Alarms Home screen shows a banner explaining that alarms cannot ring until enabled in iOS Settings

### Alarm Actions

- [x] **ACT-01**: User can tap Skip Next on the Next Alarm card to cancel exactly one occurrence of a repeating alarm while later occurrences stay scheduled, and Skip Next on a one-time alarm disables it; `skippedOccurrence` clears once that time passes
- [x] **ACT-02**: User can tap "I'm Up (Turn Off Alarm)" on the Alarms Home card, once inside the sunrise window (T-X min), to cancel exactly that occurrence before it rings; later occurrences are unaffected
- [x] **ACT-03**: AlarmScheduler observes `alarmUpdates`, and when an alarm is dismissed or I'm Up is used it stores a `WakeRecord` with the scheduled time, dismissed time and `dismissedEarly`
- [x] **ACT-04**: When an alarm fires while Birdi is in the foreground, Birdi detects it through `alarmUpdates` and presents a full-screen Active Alarm view with Slide to Wake, in addition to AlarmKit's banner

### Wake-Up Check

- [x] **CHK-01**: The Alarm Editor has a Wake-Up Check section (toggle plus delay, default 5 minutes) that requests notification permission just-in-time, and when notifications are denied the toggle is hidden with a short note and fallback messages appear in-app on next open
- [x] **CHK-02**: With Wake-Up Check on, a notification "Are you up?" with an "I'm up" action arrives at the original time plus the delay, and an AlarmKit alarm is pre-scheduled 60 seconds later; tapping "I'm up" cancels that alarm and sets `wakeUpCheckPassed = true`; tapping the notification, or opening Birdi while the check is pending (from the moment the alarm rings until the follow-up rings, even when the notification was missed or hidden by Do Not Disturb), shows a full-screen "Are you up?" prompt whose "I'm up" button does the same and whose "Not yet" button closes it without cancelling the alarm and without asking again in that foreground session; otherwise the alarm rings; the check runs once only

### Alarms Home and Editor

- [x] **HOME-01**: User can see a native list of all alarms on Alarms Home and add, edit, enable or disable, and delete alarms
- [x] **HOME-02**: A Next Alarm card at the top of Alarms Home shows the next ring time and the sunrise start time, with a one-tap Skip Next
- [x] **HOME-03**: When there are no alarms, Alarms Home shows an empty state with a subtle Birdi mascot (placeholder art until Phase 6)
- [x] **EDIT-01**: User can create or edit an alarm in a Form sheet Schedule section: time, repeat days (Sunday to Saturday, empty means one-time), label and enabled state
- [x] **EDIT-02**: The Alarm Editor Sunrise section (enable, duration of 10, 15, 20 or 30 minutes, screen sunrise toggle) and Audio section (pre-alarm sound, alarm tone, pre-alarm max volume) store their settings and plainly state that sunrise and pre-alarm audio need Bedside Mode (DEC-03)

### Widgets

- [x] **WGT-01**: BirdiWidgets renders the AlarmKit alert on the Lock Screen, Dynamic Island and StandBy from `BirdiAlarmMetadata` (label, sunrise time, challenge flag) without an App Group

### Settings

- [x] **SET-01**: A Settings screen has a per-device "Ring Alarms on This Device" toggle (default on for iPhone, off for iPad) that AlarmScheduler respects
- [x] **SET-02**: A Settings Bedside Mode section explains that the phone stays unlocked in Bedside Mode, includes a brief Guided Access setup tip, and advises keeping the phone uncovered on the nightstand
- [x] **SET-03**: Settings, then About, then Acknowledgements lists every sound's title, author, source URL and license, generated from `sounds.json`
- [ ] **SET-04**: Settings has a Watch Haptics toggle that turns the T-5 minute wrist taps on or off
- [ ] **SET-05**: Settings has a Permissions status list showing the state of each permission Birdi uses (alarms, notifications, camera, microphone and speech, calendar) with a link to iOS Settings

### Bedside Mode

- [x] **BED-01**: User can start Bedside Mode from the Next Alarm card and see a full-screen pure black OLED cover with an ultra-dim, red-shifted clock; tapping peeks and swiping up exits
- [x] **BED-02**: Entering Bedside Mode saves the current screen brightness and disables auto-lock; exiting Bedside Mode or dismissing the alarm restores the brightness and re-enables auto-lock
- [x] **BED-03**: Entering Bedside Mode while unplugged warns the user, and if battery drops below 15% while unplugged Bedside Mode exits automatically and shows "Bedside Mode paused to save battery. Your alarm is still set."
- [x] **BED-04**: The Bedside Mode clock drifts a few pixels every minute to prevent OLED burn-in

### Sunrise

- [x] **SUN-01**: In Bedside Mode during the T-X window (the configured 10, 15, 20 or 30 minutes), the screen ramps from 1800K to 5500K and from 0% to 100% brightness, transitioning smoothly from black into a full-screen sunrise gradient with an I'm Up button
- [x] **SUN-02**: SunriseEngine re-applies the target brightness on a timer so iOS Auto-Brightness does not undo the ramp
- [x] **SUN-03**: `NoOpLightControlService` is injected, SunriseEngine sends throttled (10 to 15 second) updates to it, and HomeKit light rows are hidden or disabled in the editor

### Audio

- [x] **AUD-01**: In Bedside Mode during the T-X window, the selected pre-alarm loop fades in up to the alarm's `preAlarmMaxVolume`, and no pre-alarm audio plays outside Bedside Mode
- [x] **AUD-02**: AudioEngine configures an `AVAudioSession` with `.playAndRecord` and `.defaultToSpeaker` and overrides to the speaker when no wired headphones are connected, so sound does not route silently to idle Bluetooth earbuds (user decision 2026-12-20). This does not apply while a call is active; AUD-03 applies then, with a `.playback` session that mixes with the call and no speaker override, and the sound plays only when iOS allows it (follows from the user decision of 2026-12-24 to keep the sound during a call)
- [x] **AUD-03**: Pre-alarm audio keeps playing during a phone call when iOS allows it, on the output iOS gives it. When iOS refuses, it pauses and resumes if the call ends before T=0. It never plays over a ringing Birdi alarm (user decision 2026-12-24)

### Sound Library

- [x] **SND-01**: The final 5 pre-alarm loops (`gentle_birds`, `soft_rain`, `ocean_waves`, `forest_stream`, `morning_forest`, seamless 1 to 3 minute `.m4a`) and 2 alarm tones (`crisp_chime`, `soft_bell`, `.caf`) replace the placeholders, all CC0 or CC BY, with the manifest license check passing

### Heavy Sleeper

- [ ] **HS-01**: The Alarm Editor has a Heavy Sleeper section with an enable toggle, challenge picker (Shake, Tap, Mantra, Photo Hunt), target count, moving tap target toggle, mantra phrase, photo target objects and an advanced Privacy Photo Picker toggle
- [ ] **HS-02**: A Heavy Sleeper alarm shows a challenge UI on the Active Alarm view with a progress counter, completing it dismisses the alarm and records `challengeCompleted` on the `WakeRecord`
- [ ] **HS-03**: Shake challenge counts shakes from the raw accelerometer magnitude (default target 50) and needs no Motion permission
- [ ] **HS-04**: Tap challenge counts taps on a static button (default target 50), with an optional moving target
- [ ] **HS-05**: Mantra challenge listens with on-device SpeechAnalyzer/SpeechTranscriber and accepts the configured phrase using fuzzy word matching, requesting Speech and Microphone permission just-in-time, and the exact permission requirements are confirmed and recorded
- [ ] **HS-06**: Photo Hunt challenge uses a live camera and Vision's built-in classifier to recognize one of the configured target objects, and the default target list is validated against the classifier's real labels
- [ ] **HS-07**: With the Privacy Photo Picker on, Photo Hunt uses PhotosPicker (no Photo Library permission), requires an EXIF original date after the alarm's scheduled time, runs the same classifier, and keeps images in memory only, never saving them
- [ ] **HS-08**: User can hold "Can't complete challenge?" for 5 seconds to fall back to the Tap challenge
- [ ] **HS-09**: When a Heavy Sleeper occurrence is scheduled, backup AlarmKit alarms are pre-scheduled about every 60 seconds from T+60s to T+30 min (timing computed and tested in BirdiCore), and all are cancelled the moment the challenge completes (DEC-02)
- [ ] **HS-10**: When the 30 minute cap is reached the backup chain stops, the `WakeRecord` is marked `backupChainExhausted`, and the user sees "Birdi stopped ringing after 30 minutes. Your next alarm is still set."
- [ ] **HS-11**: Camera, microphone and speech permissions are requested just-in-time, and if one is denied or revoked Birdi switches the challenge to Tap and tells the user in plain English ("Camera access is off. Birdi switched your alarm challenge to Tap." or "Microphone access is off. Birdi switched your alarm challenge to Tap."), showing the message in-app on next open if notifications are denied
- [ ] **HS-12**: A Wake-Up Check alarm that goes unanswered rings with the Heavy Sleeper challenge when Heavy Sleeper is on for that alarm
- [ ] **HS-13**: A ringing Heavy Sleeper alarm, including each backup, offers an "Open challenge" button that opens Birdi straight to the challenge (after unlock if iOS requires it); confirmed from the Lock Screen on a device
- [ ] **HS-14**: While a challenge is unfinished, opening Birdi by any route shows it, including between rings and after a force-quit, until it is completed or the 30 minute cap is reached

### Morning Briefing

- [ ] **BRF-01**: A Morning Briefing Card sheet shows the Birdi mascot with a greeting, the wake streak and a scrollable list of today's calendar events
- [ ] **BRF-02**: Calendar access (EventKit) is requested just-in-time, and if denied the calendar section is omitted from the briefing
- [ ] **BRF-03**: BirdiCore computes the wake streak as consecutive days (going backward from today) that had a scheduled occurrence and a `WakeRecord` with `wakeUpCheckPassed != false` and `backupChainExhausted == false`, where days with no scheduled alarm or a skipped occurrence neither count nor break the streak, proven by Linux tests
- [ ] **BRF-04**: The briefing opens on dismiss when the app is in the foreground, and when the alarm was dismissed from the Lock Screen it appears on the next app open within 3 hours and is not shown twice (`briefingShown`)
- [ ] **BRF-05**: BriefingService fetches calendar events and weather in parallel through `WeatherProvider`, with `NoOpWeatherProvider` injected so no weather section appears yet

### Apple Watch

- [ ] **WCH-01**: A BirdiWatch watchOS app target (depends on BirdiCore only) is in `project.yml`, builds in CI and installs on the Apple Watch from TestFlight
- [ ] **WCH-02**: WatchSyncService pushes the next alarm timestamp and haptic lead time to the Watch with WatchConnectivity `updateApplicationContext`
- [ ] **WCH-03**: The Watch schedules a Smart Alarm `WKExtendedRuntimeSession` with `start(at:)` and delivers repeating silent haptic taps at T-5 minutes using `notifyUser(hapticType:)`, rescheduling on every context update and on app launch because only one session can be scheduled at a time
- [ ] **WCH-04**: The T-5 minute haptic is suppressed when the Watch is charging

### Portability and Reset

- [ ] **PRT-01**: BirdiCore defines the `.birdi` DTOs and schema validation (`schemaVersion: 1`), tested on Linux
- [ ] **PRT-02**: User can export alarms from Settings, then Advanced, as a versioned JSON `.birdi` file through `.fileExporter`, with an "Include HomeKit Devices" toggle default off (accessory IDs exported as `[]` while `homeKitConfigured` stays true), and skip state and local AlarmKit IDs are never exported
- [ ] **PRT-03**: User can import a `.birdi` file, which validates `schemaVersion`, previews the alarm count, lets the user choose Merge or Replace, and then runs `AlarmScheduler.resyncAll()`
- [ ] **PRT-04**: User can run Reset App Settings, which restores preferences to defaults and keeps alarms
- [ ] **PRT-05**: User can run Full Factory Reset, which cancels all AlarmKit schedules, wipes alarms and history, and restores defaults

### Sync and Ecosystem

- [ ] **SYNC-01**: App Groups and iCloud capabilities are enabled (App IDs, entitlements, signing still working in CI), and the SwiftData store moves to the App Group container without losing existing alarms
- [ ] **SYNC-02**: SwiftData syncs alarms and history through the CloudKit Private Database across the user's devices, while each device keeps scheduling its own AlarmKit alarms independently
- [ ] **SYNC-03**: User preferences sync through `NSUbiquitousKeyValueStore`, excluding per-device settings such as Ring Alarms on This Device
- [ ] **HKT-01**: A real `HomeKitService` replaces the no-op: user can pick lights in the Alarm Editor, the lights mirror the sunrise curve with throttled updates, and if HomeKit access is denied the alarm runs screen sunrise only
- [ ] **HKT-02**: With "Only When Home" on, CoreLocation checks that the user is home before turning lights on, and if Location is denied or revoked lights are skipped with the message "Location access is off. Birdi skipped your smart lights because it could not check if you are home."
- [ ] **HKT-03**: Before each 10 to 15 second brightness step, HomeKitService checks whether the bulb drifted from the last sent value and, if so, yields control for the rest of the session
- [ ] **HKT-04**: When lights are unreachable the alarm still runs with screen sunrise only and the user sees "Birdi could not reach your smart lights. Your alarm ran with screen sunrise only."
- [ ] **HKT-05**: Importing a `.birdi` file resolves HomeKit accessory UUIDs three ways and shows a post-import prompt so the user can map lights on the new device
- [ ] **WX-01**: A real `WeatherKitService` replaces the no-op, and the Morning Briefing shows today's weather
- [ ] **WX-02**: Weather location access is requested just-in-time, and if denied the user can enter a city or ZIP code manually or the weather section is omitted
- [ ] **BLK-01**: Anti-doomscrolling blocks selected apps each morning using FamilyControls, ManagedSettings and DeviceActivityMonitor (Apple distribution entitlement approved 2026-12-26)

### Polish and Validation

- [ ] **POL-01**: The final App Icon with the Birdi mascot ships in the app
- [ ] **POL-02**: Final mascot art appears in the Empty Alarms state and the Morning Briefing header, and nowhere else in the app (DEC-14)
- [ ] **POL-03**: Every user-facing notification, alert and tip is short, plain English and contains no em dashes, checked in a copy audit
- [ ] **POL-04**: Typography and transitions are refined based on notes from real daily use
- [ ] **VAL-01**: The user runs Birdi as their only alarm for 14 straight days with zero missed or wrong-time alarms (v1 success metric)

## v2 Requirements

Deferred to a future release. Tracked but not in the current roadmap.

### Snooze

- **SNZ-01**: User can set custom Snooze intervals (Snooze is intentionally absent from v1)

### Wind-Down

- **WND-01**: User can run a bedtime Wind-Down sunset routine

## Out of Scope

Explicitly excluded. Documented to prevent scope creep.

| Feature | Reason |
|---------|--------|
| Snooze in v1 | Intentionally omitted (DEC-10); custom intervals are a v2 item |
| Screen sunrise or pre-alarm audio outside Bedside Mode | iOS suspends background apps; Bedside-only is a locked decision (DEC-03) |
| AlarmKit weekly repeat schedules | Cannot skip a single occurrence; rolling one-shots are locked (DEC-01) |
| Heavy Sleeper backup chain beyond 30 minutes | Capped at 30 minutes by locked decision (DEC-02) |
| Accounts, telemetry, third-party analytics | Privacy and ownership stance (DEC-13) |
| NC or ND licensed sounds | Birdi may ship on the App Store; looping, trimming and fading are modifications (DEC-05) |
| Building on a local Mac | The 2018 MacBook Air cannot run Xcode 26; CI on GitHub Actions is the build path (DEC-04) |
| Hand-editing `.pbxproj` | Project is generated by XcodeGen (DEC-06) |
| Mascot anywhere beyond App Icon, Empty Alarms state and Briefing header | Mascot restraint (DEC-14) |

## Traceability

Which phases cover which requirements. Each requirement maps to exactly one phase.

| Requirement | Phase | Status |
|-------------|-------|--------|
| FND-01 | Phase 1 | Complete |
| FND-02 | Phase 1 | Complete |
| FND-03 | Phase 1 | Complete |
| FND-04 | Phase 1 | Complete |
| FND-05 | Phase 1 | Complete |
| FND-06 | Phase 1 | Complete |
| FND-07 | Phase 1 | Complete |
| DATA-01 | Phase 1 | Complete |
| DATA-02 | Phase 1 | Complete |
| DATA-03 | Phase 1 | Complete |
| DATA-04 | Phase 1 | Complete |
| DATA-05 | Phase 1 | Complete |
| DATA-06 | Phase 1 | Complete |
| SCHED-01 | Phase 1 | Complete |
| SCHED-02 | Phase 1 | Complete |
| SCHED-03 | Phase 1 | Complete |
| SCHED-04 | Phase 1 | Complete |
| SCHED-05 | Phase 1 | Complete |
| SCHED-06 | Phase 1 | Complete |
| SCHED-07 | Phase 1 | Complete |
| ACT-01 | Phase 1 | Complete |
| ACT-02 | Phase 1 | Complete |
| ACT-03 | Phase 1 | Complete |
| ACT-04 | Phase 2 | Complete |
| CHK-01 | Phase 1 | Complete |
| CHK-02 | Phase 1 | Complete |
| HOME-01 | Phase 1 | Complete |
| HOME-02 | Phase 1 | Complete |
| HOME-03 | Phase 1 | Complete |
| EDIT-01 | Phase 1 | Complete |
| EDIT-02 | Phase 1 | Complete |
| WGT-01 | Phase 1 | Complete |
| SET-01 | Phase 1 | Complete |
| SET-02 | Phase 2 | Complete |
| SET-03 | Phase 2 | Complete |
| SET-04 | Phase 4 | Pending |
| SET-05 | Phase 4 | Pending |
| BED-01 | Phase 2 | Complete |
| BED-02 | Phase 2 | Complete |
| BED-03 | Phase 2 | Complete |
| BED-04 | Phase 2 | Complete |
| SUN-01 | Phase 2 | Complete |
| SUN-02 | Phase 2 | Complete |
| SUN-03 | Phase 2 | Complete |
| AUD-01 | Phase 2 | Complete |
| AUD-02 | Phase 2 | Complete |
| AUD-03 | Phase 2 | Complete |
| SND-01 | Phase 2 | Complete |
| HS-01 | Phase 3 | Pending |
| HS-02 | Phase 3 | Pending |
| HS-03 | Phase 3 | Pending |
| HS-04 | Phase 3 | Pending |
| HS-05 | Phase 3 | Pending |
| HS-06 | Phase 3 | Pending |
| HS-07 | Phase 3 | Pending |
| HS-08 | Phase 3 | Pending |
| HS-09 | Phase 3 | Pending |
| HS-10 | Phase 3 | Pending |
| HS-11 | Phase 3 | Pending |
| HS-12 | Phase 3 | Pending |
| HS-13 | Phase 3 | Pending |
| HS-14 | Phase 3 | Pending |
| BRF-01 | Phase 4 | Pending |
| BRF-02 | Phase 4 | Pending |
| BRF-03 | Phase 4 | Pending |
| BRF-04 | Phase 4 | Pending |
| BRF-05 | Phase 4 | Pending |
| WCH-01 | Phase 4 | Pending |
| WCH-02 | Phase 4 | Pending |
| WCH-03 | Phase 4 | Pending |
| WCH-04 | Phase 4 | Pending |
| PRT-01 | Phase 4 | Pending |
| PRT-02 | Phase 4 | Pending |
| PRT-03 | Phase 4 | Pending |
| PRT-04 | Phase 4 | Pending |
| PRT-05 | Phase 4 | Pending |
| SYNC-01 | Phase 5 | Pending |
| SYNC-02 | Phase 5 | Pending |
| SYNC-03 | Phase 5 | Pending |
| HKT-01 | Phase 5 | Pending |
| HKT-02 | Phase 5 | Pending |
| HKT-03 | Phase 5 | Pending |
| HKT-04 | Phase 5 | Pending |
| HKT-05 | Phase 5 | Pending |
| WX-01 | Phase 5 | Pending |
| WX-02 | Phase 5 | Pending |
| BLK-01 | Phase 5 | Pending |
| POL-01 | Phase 6 | Pending |
| POL-02 | Phase 6 | Pending |
| POL-03 | Phase 6 | Pending |
| POL-04 | Phase 6 | Pending |
| VAL-01 | Phase 6 | Pending |

**Coverage:**
- v1 requirements: 92 total
- Mapped to phases: 92
- Unmapped: 0

**Per phase:** Phase 1: 32, Phase 2: 14, Phase 3: 14, Phase 4: 16, Phase 5: 11, Phase 6: 5.

---
*Requirements defined: 2026-12-17*
*Last updated: 2026-12-26 after moving BLK-01 into Phase 5 (entitlement approved)*

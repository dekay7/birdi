# Roadmap: Birdi

## Overview

Birdi goes from an empty repository to the author's daily-driver alarm in six phases that follow the blueprint's build order. Phase 1 builds the reliable core: the Linux-testable BirdiCore scheduling logic, the XcodeGen project and CI, local SwiftData models, the rolling 14-day AlarmKit scheduler, Alarms Home, the Alarm Editor, Skip Next, I'm Up and Wake-Up Check. Phase 2 adds the signature wake-up experience in Bedside Mode: the screen sunrise, pre-alarm soundscapes and the final sound library. Phase 3 adds Heavy Sleeper challenges enforced by a 30-minute backup alarm chain. Phase 4 adds the Morning Briefing, the Apple Watch haptic companion and `.birdi` portability. Phase 5 spends the paid-account and Screen Time entitlements on iCloud sync, HomeKit lights, WeatherKit and Morning App Blocking. Phase 6 polishes copy, mascot art and transitions, and closes the project with the 2-week daily-driver trial that defines v1 success.

Apple Developer enrollment was purchased on 2026-12-17 and is active as of 2026-12-17. Phase 1 keeps its A, B, C order as the build order, no longer a gate: Linux and simulator work comes first, signing, bundle ID registration, the App Store Connect API key and the TestFlight workflow follow as soon as the Xcode project builds in CI, and the on-device AlarmKit spike comes last.

Granularity is not set in config; the 6-phase structure follows the blueprint as directed by the user.

## Phases

**Phase Numbering:**
- Integer phases (1, 2, 3): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [x] **Phase 1: Core Alarm Engine & Local Data** - Linux-tested scheduling core, XcodeGen project and CI, local models, rolling AlarmKit scheduler, Alarms Home and Editor, Skip Next, I'm Up, Wake-Up Check, the TestFlight deploy pipeline and the device spike (completed 2026-12-20, closed with the multi-day unopened-app check skipped by the user; see 01-VERIFICATION.md and 01-UAT.md)
- [x] **Phase 2: Sunrise Engine & Audio** - Bedside Mode, Kelvin sunrise ramp, pre-alarm soundscapes, foreground Active Alarm view and the final 5 loops + 2 tones (completed 2026-12-26)
- [ ] **Phase 3: Heavy Sleeper Challenges** - Shake, Tap, Mantra and Photo Hunt challenges, 30-minute backup chain, escape hatch and permission fallbacks
- [ ] **Phase 4: Briefing, Watch & Portability** - Morning Briefing with wake streak and calendar, Apple Watch haptic taps, `.birdi` export/import and reset flows
- [ ] **Phase 5: Paid Entitlements & Ecosystem** - App Groups, CloudKit sync, real HomeKit sunrise lights, WeatherKit weather and Morning App Blocking (Screen Time)
- [ ] **Phase 6: UX Curation & Polish** - Final icon, mascot art, copy audit, typography and transitions, plus the 2-week daily-driver trial

## Phase Details

### Phase 1: Core Alarm Engine & Local Data
**Goal**: The user can set one-time and repeating alarms that ring at the correct wall-clock time, skip a single day, wake up early, and optionally confirm they are awake, all backed by a Linux-tested scheduling core and a CI pipeline that ships signed builds to TestFlight.
**Depends on**: Nothing (first phase)
**Requirements**: FND-01, FND-02, FND-03, FND-04, FND-05, FND-06, FND-07, DATA-01, DATA-02, DATA-03, DATA-04, DATA-05, DATA-06, SCHED-01, SCHED-02, SCHED-03, SCHED-04, SCHED-05, SCHED-06, SCHED-07, ACT-01, ACT-02, ACT-03, CHK-01, CHK-02, HOME-01, HOME-02, HOME-03, EDIT-01, EDIT-02, WGT-01, SET-01
**Success Criteria** (what must be TRUE):
  1. User can create, edit, enable or disable, and delete one-time and repeating alarms from Alarms Home; the Next Alarm card shows the next ring time and sunrise start time; an empty list shows the mascot placeholder; and denying alarm permission shows a banner explaining that alarms cannot ring until enabled in iOS Settings
  2. User can tap Skip Next to skip exactly one day of a repeating alarm (a one-time alarm is disabled instead), tap I'm Up inside the sunrise window to cancel that day's ring, and with Wake-Up Check on gets an "Are you up?" notification where "I'm up", on the notification or on the full-screen prompt it opens, stops the follow-up alarm and ignoring it lets the alarm ring 60 seconds later
  3. `swift test` on Linux passes for BirdiCore covering DST spring-forward and fall-back, the 14-day rolling window, skip and Wake-Up Check timing, and GitHub Actions on every push generates the project, builds all targets for the simulator, runs tests, and fails when `sounds.json` lists an NC/ND license, a missing file or an unlisted sound
  4. A signed TestFlight build produced by the CI deploy workflow installs on the user's iPhone, and an alarm set in it rings at the chosen time with the chosen bundled tone while the app is closed and the phone is locked, showing the BirdiWidgets Lock Screen alert
  5. After a time zone change, and after several days without opening the app, alarms still ring at the correct local time, and the device spike has recorded AlarmKit's custom tone format, length and location limits and the foreground banner behavior
**Plans:** 20/20 plans executed (13 waves)
Plans:
**Wave 1**
- [x] 01-01-PLAN.md: BirdiCore package, DST-correct occurrences, 14-day window, Wake-Up Check timing, resync diff (Linux tests)
- [x] 01-02-PLAN.md: sounds.json manifest, 4 generated CC0 tones, fail-closed license checker

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 01-03-PLAN.md: BirdiCore Skip Next/Undo, edit and toggle rules, I'm Up window, Next Alarm summary, reconcile
- [x] 01-04-PLAN.md: Codable configs with decodeIfPresent, AlarmDraft with D-05 defaults and validation, SoundCatalog
- [x] 01-05-PLAN.md: repo visibility, CI scope and bundle ID decisions, GitHub remote, guards, Linux CI

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 01-06-PLAN.md: XcodeGen project, BirdiShared and BirdiAlarmMetadata, widget target, macOS CI

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 01-07-PLAN.md: config storage decision, versioned CloudKit-safe SwiftData models, light and weather protocols
- [x] 01-08-PLAN.md: App IDs, app record, API key secrets, TestFlight deploy workflow, first install of the early app (step C, wave 4)
- [x] 01-10-PLAN.md: BirdiWidgets Lock Screen, Dynamic Island and StandBy presentation from metadata

**Wave 5** *(blocked on Wave 4 completion)*
- [x] 01-09-PLAN.md: AlarmEngine over AlarmKit, per-device store, AlarmScheduler, AlarmLibrary CRUD

**Wave 6** *(blocked on Wave 5 completion)*
- [x] 01-11-PLAN.md: dismissal recording, one-time auto-disable, Skip Next/Undo/I'm Up through the library
- [x] 01-12-PLAN.md: app shell, Alarms Home, editor Schedule section, denied banner, resync triggers, background refresh
- [x] 01-15-PLAN.md: AlarmKit Lab and spike sound variants

**Wave 7** *(blocked on Wave 6 completion)*
- [x] 01-13-PLAN.md: Next Alarm card, row skip, empty state, Settings ring toggle, editor Sunrise and Audio sections

**Wave 8** *(blocked on Wave 7 completion)*
- [x] 01-14-PLAN.md: Wake-Up Check notification, follow-up alarm, confirm path, editor section, denied fallback

**Wave 9** *(blocked on Wave 8 completion)*
- [x] 01-16-PLAN.md: device spike and acceptance (FND-07, success criteria 4 and 5), apply measurements (step C)

**Wave 10** *(blocked on Wave 9 completion)*
- [x] 01-17-PLAN.md: gap closure from the build 3 device session: notification tap crash fix (delegate completion on the main actor) and the time zone change notice (Home banner plus one local notification)

**Wave 11** *(blocked on Wave 10 completion)*
- [x] 01-18-PLAN.md: gap closure from the build 3 device session: one full-screen "Are you up?" prompt, driven by one BirdiCore rule, that the notification body tap and opening Birdi while a Wake-Up Check is pending both show, with I'm up and Not yet; follow-up offset wording 30 s to 60 s

**Wave 12** *(blocked on Wave 11 completion)*
- [x] 01-19-PLAN.md: gap closure from the Phase 1 code review: a failed store open, saved-alarm read or AlarmKit read pauses the resync instead of cancelling alarms (CR-01, WR-02), deploy gated on checks and on main only (WR-06), private folders in .gitignore (WR-07)

**Wave 13** *(blocked on Wave 12 completion)*
- [x] 01-20-PLAN.md: gap closure from the build 7 device session: a Not yet button on the Are you up notification that changes nothing else, a Previews and tests screen under Settings, Diagnostics that shows the prompt, notifications and banners with sample data (no preview touches real state), and a Background refresh status block (CHK-02, SCHED-03, SCHED-04, SCHED-07)
**Sequencing (build order)**: Apple Developer enrollment is active as of 2026-12-17, so A, B, C is the build order, not a gate. (A) Linux first, no Apple account needed: BirdiCore with `swift test`, `project.yml`, sound manifest and license check, simulator build and test CI. (B) Simulator-verifiable app work: BirdiShared models and protocols, `BirdiAlarmMetadata`, AlarmScheduler, Alarms Home, Alarm Editor, Settings toggle, Skip Next, I'm Up, Wake-Up Check, BirdiWidgets. (C) Apple account work: bundle ID registration, App Store Connect app record and API key, signing and the TestFlight deploy workflow (plan 01-08, moved up by user decision 2026-12-18 to run in wave 4, as soon as the Xcode project builds in CI, so signing and upload problems show up early; its first build is the early app), then the on-device AlarmKit spike last (plan 01-16) (FND-05, FND-06, FND-07; success criteria 4 and 5). Phase 1 cannot close until (C) is done.
**UI hint**: yes

### Phase 2: Sunrise Engine & Audio
**Goal**: The user can start Bedside Mode at night and wake to a screen sunrise and a gentle nature soundscape that finish exactly as the alarm rings, with the final sound library in place.
**Depends on**: Phase 1 (scheduler, models, and the device spike's AlarmKit tone limits)
**Requirements**: BED-01, BED-02, BED-03, BED-04, SUN-01, SUN-02, SUN-03, AUD-01, AUD-02, AUD-03, ACT-04, SND-01, SET-02, SET-03
**Success Criteria** (what must be TRUE):
  1. User can start Bedside Mode from the Next Alarm card and see a pure black screen with an ultra-dim red-shifted clock that drifts a few pixels each minute, tap to peek, swipe up to exit, and sees brightness and auto-lock restored on exit, with a warning on entry when unplugged and an automatic exit with "Bedside Mode paused to save battery. Your alarm is still set." below 15% battery
  2. In Bedside Mode during the sunrise window (10, 15, 20 or 30 minutes) the screen ramps from 1800K to 5500K and from 0% to 100% brightness with an I'm Up button, the chosen pre-alarm loop fades in up to the alarm's max volume through the speaker, it keeps playing during a phone call when iOS allows it, on the output iOS gives it (when iOS refuses, it pauses and resumes if the call ends before the alarm time, and it never plays over a ringing Birdi alarm), and outside Bedside Mode nothing plays or ramps while the Alarm Editor says so plainly
  3. When an alarm fires while Birdi is open, the user sees a full-screen Active Alarm view with Slide to Wake, and dismissing it restores the pre-Bedside brightness
  4. The 5 pre-alarm loops and 2 alarm tones are real CC0 or CC BY recordings, the CI license check passes with them, Settings, About, Acknowledgements credits each one, and Settings explains the Guided Access tip and keeping the phone uncovered
**Plans:** 15/15 plans complete (10 waves)
Plans:
**Wave 1**
- [x] 02-01-PLAN.md: Bedside Mode tracer: card button, black cover with dim clock, swipe-up exit, brightness and auto-lock saved and restored, background exit, crash recovery, guard 13
- [x] 02-02-PLAN.md: Settings Bedside Mode section, About and Acknowledgements generated from sounds.json, Bedside-only editor copy
- [x] 02-03-PLAN.md: Sound pipeline (loop maker, per-kind checker), CC0/CC BY shortlist, user listening and download checkpoint

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 02-04-PLAN.md: Tap to peek, minute clock drift, I'm Up reveal in the window, card availability
- [x] 02-05-PLAN.md: Ring detection from alarmUpdates (RingTracker), Bedside exits when the alarm stops
- [x] 02-06-PLAN.md: Final 6 loops and 4 tones processed, credited and enforced by the checker

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 02-07-PLAN.md: Sunrise wash on the eased curve, brightness re-apply, throttled light updates
- [x] 02-08-PLAN.md: Active Alarm view with Slide to Wake, AlarmKit stop, prompt waits for the cover

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 02-09-PLAN.md: Pre-alarm loop fade-in, speaker routing, call pause and resume, guard 14

**Wave 5** *(blocked on Wave 4 completion)*
- [x] 02-10-PLAN.md: Unplugged, low battery and low volume entry gates, low battery and alarm-changed exits with Home notices

**Wave 6** *(blocked on Wave 5 completion)*
- [x] 02-11-PLAN.md: gap closure from the Phase 2 verification: the saved brightness is kept until a restore written in the foreground, also through a phone call and Slide to Wake (CR-01, D-23)

**Wave 7** *(blocked on Wave 6 completion)*
- [x] 02-12-PLAN.md: gap closure from a user request: a phone call at any time of night suspends Bedside Mode instead of ending it, with or without a pre-alarm sound (D-24)

**Wave 8** *(blocked on Wave 7 completion)*
- [x] 02-13-PLAN.md: gap closure from UAT: the old brightness comes back as soon as Birdi stops being active in Bedside Mode, with or without a call, and the screen dims again on return (G-02-2, G-02-17)

**Wave 9** *(blocked on Wave 8 completion)*
- [x] 02-14-PLAN.md: gap closure from UAT: the Active Alarm shows on top of an open alarm editor, Settings or anything else in Birdi, and unsaved edits stay (G-02-20)

**Wave 10** *(blocked on Wave 9 completion)*
- [x] 02-15-PLAN.md: gap closure from UAT: the pre-alarm sound keeps playing during a phone call when iOS allows it, with pause and resume as the fallback (G-02-19)
**UI hint**: yes

### Phase 3: Heavy Sleeper Challenges
**Goal**: A user who sets Heavy Sleeper on an alarm cannot silence it without proving they are awake, and the alarm keeps coming back for up to 30 minutes even if they force-quit or tap Stop on the Lock Screen.
**Depends on**: Phase 2 (Active Alarm view and Bedside Mode)
**Requirements**: HS-01, HS-02, HS-03, HS-04, HS-05, HS-06, HS-07, HS-08, HS-09, HS-10, HS-11, HS-12, HS-13, HS-14
**Success Criteria** (what must be TRUE):
  1. User can turn on Heavy Sleeper for an alarm, pick Shake, Tap, Mantra or Photo Hunt, and when the alarm rings the challenge view shows a progress counter and the alarm only dismisses after the challenge is completed (50 shakes or taps by default, the spoken mantra phrase, or a photo of one of the target objects)
  2. If the user force-quits Birdi or taps Stop on the Lock Screen, backup alarms keep ringing about every 60 seconds until the challenge is completed, and at 30 minutes they stop and the user sees "Birdi stopped ringing after 30 minutes. Your next alarm is still set."
  3. User can hold "Can't complete challenge?" for 5 seconds to fall back to the Tap challenge
  4. If camera, microphone or speech access is denied or revoked, the challenge switches to Tap with a plain-English message (shown in-app on next open if notifications are denied), and with the Privacy Photo Picker on, Photo Hunt works from a recent photo without any Photo Library permission
  5. An unanswered Wake-Up Check alarm rings with the Heavy Sleeper challenge when Heavy Sleeper is on
  6. With Birdi closed, the alarm's "Open challenge" button leads to the challenge from the Lock Screen, and opening Birdi any other way while it is unfinished shows it too
**Plans:** 11/18 plans executed (8 waves)
Plans:
**Wave 1**
- [x] 03-01-PLAN.md: backup chain test on the user's phone, stops the phase if backups go silent (D-15)
- [x] 03-02-PLAN.md: BirdiCore counts, phrase, object catalog and photo date rule
- [x] 03-03-PLAN.md: BirdiCore shake detector, mantra matcher and moving button positions
- [x] 03-04-PLAN.md: Open challenge App Intent and alert button

**Wave 2** *(03-09 needs a passed 03-01)*
- [x] 03-05-PLAN.md: BirdiCore challenge record, 30-minute rule and all challenge copy
- [x] 03-06-PLAN.md: camera and microphone access, iOS permission texts, motion samples
- [x] 03-07-PLAN.md: on-device speech listener and speech model readiness
- [x] 03-08-PLAN.md: photo classifier and live camera
- [x] 03-09-PLAN.md: BirdiCore backup chain, pause rule and alarm replacement

**Wave 3** *(this and every later wave needs a passed 03-01)*
- [x] 03-10-PLAN.md: scheduler keeps chains and challenge records through every resync
- [x] 03-11-PLAN.md: Heavy Sleeper section in the Alarm Editor

**Wave 4**
- [ ] 03-12-PLAN.md: challenge coordinator, every way into Birdi, pause during progress

**Wave 5**
- [ ] 03-13-PLAN.md: ringing screen, Tap, Shake, escape hatch and end screens
- [ ] 03-14-PLAN.md: lock on editing, turning off and deleting during a challenge

**Wave 6**
- [ ] 03-15-PLAN.md: Mantra and Photo Hunt screens, Try a challenge
- [ ] 03-16-PLAN.md: end after 30 minutes, switch to Tap, notifications and Home notices

**Wave 7**
- [ ] 03-17-PLAN.md: I'm Up requires the challenge

**Wave 8**
- [ ] 03-18-PLAN.md: TestFlight build and one session of phone checks
**UI hint**: yes

### Phase 4: Briefing, Watch & Portability
**Goal**: After waking the user sees a Morning Briefing with their streak and day, an Apple Watch gives a silent wrist tap before the alarm, and alarms can be moved between installs with a `.birdi` file.
**Depends on**: Phase 3 (wake streak needs challenge and backup-chain results in WakeRecord)
**Requirements**: BRF-01, BRF-02, BRF-03, BRF-04, BRF-05, WCH-01, WCH-02, WCH-03, WCH-04, PRT-01, PRT-02, PRT-03, PRT-04, PRT-05, SET-04, SET-05
**Success Criteria** (what must be TRUE):
  1. After dismissing an alarm in the app the user sees a Morning Briefing with the mascot, a greeting, the wake streak and today's calendar events; if the alarm was dismissed from the Lock Screen the briefing appears once on the next open within 3 hours; and if calendar access is denied the calendar section is simply absent
  2. The wake streak counts consecutive scheduled days where the user woke without exhausting the backup chain or failing a Wake-Up Check, and days with no alarm or a skipped alarm neither add to it nor reset it
  3. User wearing an Apple Watch from TestFlight feels silent wrist taps 5 minutes before the alarm, none when the Watch is charging, and can turn Watch Haptics off in Settings
  4. User can export alarms to a `.birdi` file, import one with an alarm-count preview and a Merge or Replace choice, and see the imported alarms scheduled right away
  5. User can run Reset App Settings (alarms kept) and Full Factory Reset (all alarms cancelled and history wiped), and see each permission's current state with a link to iOS Settings
**Plans**: TBD
**UI hint**: yes

### Phase 5: Paid Entitlements & Ecosystem
**Goal**: The user's alarms follow them across devices, a smart-home sunrise mirrors the screen sunrise when they are home, the Morning Briefing shows the weather, and Morning App Blocking can shield selected apps each morning.
**Depends on**: Phase 4 (`.birdi` import, Briefing and SunriseEngine protocols to swap into) and an active paid Apple Developer account (Screen Time distribution entitlement approved as of 2026-12-26)
**Requirements**: SYNC-01, SYNC-02, SYNC-03, HKT-01, HKT-02, HKT-03, HKT-04, HKT-05, WX-01, WX-02, BLK-01
**Success Criteria** (what must be TRUE):
  1. After the App Groups and iCloud entitlements are turned on, all existing alarms are still there, and an alarm created on one signed-in device appears on another while each device still schedules and rings its own alarms
  2. User can pick HomeKit lights for an alarm and, when they are home, the lights follow the sunrise curve; the alarm still runs screen sunrise only, with a plain-English message, when HomeKit is denied, lights are unreachable, location is off or the user is away
  3. If the user changes a bulb by hand during the sunrise, Birdi stops overriding it for that session
  4. Importing a `.birdi` file on a new device prompts the user to map their lights, and the Morning Briefing shows today's weather, with a manual city or ZIP option or no weather section if location is denied
  5. User can opt in to Morning App Blocking using FamilyControls, ManagedSettings and DeviceActivityMonitor to block selected apps each morning; if Screen Time authorization is denied or revoked, alarms still ring normally with a plain-English message
**Plans**: TBD
**UI hint**: yes

### Phase 6: UX Curation & Polish
**Goal**: Birdi looks and reads as finished after real daily use, and the 2-week daily-driver trial proves v1 works.
**Depends on**: Phase 5
**Requirements**: POL-01, POL-02, POL-03, POL-04, VAL-01
**Success Criteria** (what must be TRUE):
  1. The final App Icon carries the Birdi mascot, the final mascot art appears in the Empty Alarms state and the Morning Briefing header, and it appears nowhere else in the app
  2. A copy audit finds every notification, alert and tip is short, plain English and free of em dashes
  3. Typography and transitions reflect the notes the user kept during daily use, and the user confirms the app feels finished
  4. The user has used Birdi as their only alarm for 14 straight days with zero missed or wrong-time alarms
**Plans**: TBD
**UI hint**: yes

## Progress

**Execution Order:**
Phases execute in numeric order: 1 → 2 → 3 → 4 → 5 → 6

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. Core Alarm Engine & Local Data | 20/20 | Complete (human checks skipped, see 01-UAT.md) | 2026-12-20 |
| 2. Sunrise Engine & Audio | 15/15 | Complete    | 2026-12-26 |
| 3. Heavy Sleeper Challenges | 11/18 | In Progress | - |
| 4. Briefing, Watch & Portability | 0/TBD | Not started | - |
| 5. Paid Entitlements & Ecosystem | 0/TBD | Not started | - |
| 6. UX Curation & Polish | 0/TBD | Not started | - |

## Backlog

### Phase 999.1: Follow-up — Phase 02 deferred UAT follow-up: Test 1 (BACKLOG)

**Goal:** Resolve the UAT checkpoint deferred during Phase 02 verification
**Source phase:** 02
**Deferred at:** 2026-12-22 during /gsd-verify-work 2 session completion
**Follow-ups:**
- [ ] Test 1: swiping up makes the bedside mode go away, but when it goes away it goes down which is the opposite direction of the swipe. can we fix this later? (deferred 2026-12-22)

### Phase 999.2: Follow-up — Phase 02 deferred UAT follow-up: Test 5 (BACKLOG)

**Goal:** Resolve the UAT checkpoint deferred during Phase 02 verification
**Source phase:** 02
**Deferred at:** 2026-12-22 during /gsd-verify-work 2 session completion
**Follow-ups:**
- [ ] Test 5: for some reason the alarm volumes have been less than that of the backgriund noise, which is fine but is the alarm volume separate? we might have to include a slider for this in the app (deferred 2026-12-22)

### Phase 999.3: Follow-up — Phase 02 deferred UAT follow-up: Test 12 (BACKLOG)

**Goal:** Resolve the UAT checkpoint deferred during Phase 02 verification
**Source phase:** 02
**Deferred at:** 2026-12-26, to be tested after the app is complete
**Follow-ups:**
- [ ] Test 12: VoiceOver: double tap Slide to Wake closes the Active Alarm screen (deferred 2026-12-26)

### Phase 999.4: Follow-up — Phase 02 deferred UAT follow-up: Test 15 (BACKLOG)

**Goal:** Resolve the UAT checkpoint deferred during Phase 02 verification
**Source phase:** 02
**Deferred at:** 2026-12-26, to be tested after the app is complete
**Follow-ups:**
- [ ] Test 15: Bedside Mode closes itself near 15% battery and Home shows the paused notice (deferred 2026-12-26)

### Phase 999.5: Follow-up — Phase 02 deferred UAT follow-up: Test 21 (BACKLOG)

**Goal:** Resolve the UAT checkpoint deferred during Phase 02 verification
**Source phase:** 02
**Deferred at:** 2026-12-26, to be tested after the app is complete
**Follow-ups:**
- [ ] Test 21: VoiceOver: exit controls stay reachable during the sunrise (deferred 2026-12-26)

### Phase 999.6: Follow-up — Phase 02 deferred UAT follow-up: Test 23 (BACKLOG)

**Goal:** Resolve the UAT checkpoint deferred during Phase 02 verification
**Source phase:** 02
**Deferred at:** 2026-12-26, to be tested after the app is complete
**Follow-ups:**
- [ ] Test 23: Updating over an old build keeps alarms with removed sounds working (deferred 2026-12-26)

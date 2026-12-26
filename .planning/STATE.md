---
gsd_state_version: "1.0"
current_phase: 03
current_phase_name: Heavy Sleeper Challenges
status: executing
stopped_at: Completed 03-12-PLAN.md
last_updated: "2026-12-26T22:04:49.770Z"
last_activity: 2026-12-26
last_activity_desc: Phase 03 execution started
state_head: 1181497e5f7f6269c663d58c9cfed215751d67b4
progress:
  total_phases: 6
  completed_phases: 2
  total_plans: 53
  completed_plans: 47
  percent: 33
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-12-17)

**Core value:** The alarm rings at the right wall-clock time, every time. Sunrise, soundscapes, Watch taps and challenges layer on top of reliable AlarmKit alarms and must never block or delay them.
**Current focus:** Phase 03 — Heavy Sleeper Challenges

## Current Position

Phase: 03 (Heavy Sleeper Challenges) — EXECUTING
Plan: 13 of 18
Status: Ready to execute
Last activity: 2026-12-26 — Phase 03 execution started

Progress: [███░░░░░░░] 33%

## Performance Metrics

**Velocity:**
- Total plans completed: 15
- Average duration: -
- Total execution time: 0.0 hours

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 02 | 15 | - | - |

**Recent Trend:**
- Last 5 plans: -
- Trend: -

*Updated after each plan completion*
**Per-Plan Metrics:**

| Plan | Duration | Tasks | Files |
|------|----------|-------|-------|
| Phase 01 P01 | 5 min | 2 tasks | 9 files |
| Phase 01 P02 | 3 min | 2 tasks | 9 files |
| Phase 01 P03 | 4 min | 3 tasks | 6 files |
| Phase 01 P04 | 3 min | 2 tasks | 6 files |
| Phase 01 P05 | 7 min | 3 tasks | 5 files |
| Phase 01 P06 | 25 min | 2 tasks | 10 files |
| Phase 01 P10 | 70 min | 2 tasks | 5 files |
| Phase 01 P08 | 30 min | 3 tasks | 7 files |
| Phase 01 P07 | 35 min | 3 tasks | 7 files |
| Phase 01 P09 | 70 min | 3 tasks | 10 files |
| Phase 01 P11 | 35 min | 2 tasks | 6 files |
| Phase 01 P12 | 17 min | 3 tasks | 11 files |
| Phase 01 P15 | 21 min | 2 tasks | 13 files |
| Phase 01 P13 | 20 min | 3 tasks | 10 files |
| Phase 01 P14 | 20 min | 3 tasks | 12 files |
| Phase 01 P17 | 31 min | 3 tasks | 13 files |
| Phase 01 P18 | 60 min | 3 tasks | 14 files |
| Phase 01 P16 | n/a | 3 tasks | 1 files |
| Phase 01 P19 | 100 min | 3 tasks | 11 files |
| Phase 01 P20 | 95min | 3 tasks | 20 files |
| Phase 02 P01 | 22 min | 3 tasks | 14 files |
| Phase 02 P02 | 23 min | 2 tasks | 8 files |
| Phase 02 P03 | 2 days (checkpoint wait) | 3 tasks | 5 files |
| Phase 02 P04 | 35min | 3 tasks | 10 files |
| Phase 02 P05 | 27min | 2 tasks | 7 files |
| Phase 02 P06 | about 2 h | 3 tasks | 22 files |
| Phase 02 P07 | 56 min | 3 tasks | 11 files |
| Phase 02 P08 | 52 min | 3 tasks | 12 files |
| Phase 02 P09 | 30min | 3 tasks | 11 files |
| Phase 02 P10 | 45min | 3 tasks | 11 files |
| Phase 02 P11 | 45 min | 2 tasks | 5 files |
| Phase 02 P12 | 29 min | 2 tasks | 6 files |
| Phase 02 P13 | 49 min | 2 tasks | 7 files |
| Phase 02 P14 | 45min | 2 tasks | 9 files |
| Phase 02 P15 | 47min | 3 tasks | 9 files |
| Phase 03 P02 | 26 min | 3 tasks | 8 files |
| Phase 03 P03 | 13 min | 3 tasks | 6 files |
| Phase 03 P04 | 39 min | 2 tasks | 3 files |
| Phase Phase 03 PP05 | 14 min | 3 tasks | 5 files |
| Phase Phase 03 PP06 | 30 min | 2 tasks | 7 files |
| Phase Phase 03 PP07 | 43 min | 2 tasks | 6 files |
| Phase Phase 03 PP08 | 18 min | 2 tasks | 4 files |
| Phase Phase 03 PP09 | 21 min | 3 tasks | 9 files |
| Phase 03 P10 | 46min | 3 tasks | 6 files |
| Phase 03 P11 | 47min | 3 tasks | 7 files |
| Phase 03 P12 | 52min | 3 tasks | 8 files |

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md (locked DEC-01..DEC-05 in the `<decisions>` block, proposed DEC-06..DEC-14 in the Key Decisions table).
Recent decisions affecting current work:

- [DEC-01, locked]: Alarms are rolling 14-day `.fixed(Date)` AlarmKit one-shots; weekly repeat is never used because it cannot skip one occurrence. `resyncAll()` runs on launch, foreground, edit, `.birdi` import, time zone change, day change and a daily `BGAppRefreshTask`.
- [DEC-02, locked]: Heavy Sleeper backup alarms ring about every 60s from T+60s to T+30min, are cancelled on challenge completion, and then stop with `backupChainExhausted`.
- [DEC-03, locked]: Screen sunrise and pre-alarm audio run only while Bedside Mode is open.
- [DEC-04, locked]: Paid Apple Developer Program from day 1; GitHub Actions macOS runners build, test, sign and upload to TestFlight; no local Mac build.
- [DEC-05, locked]: v1 ships 6 pre-alarm loops and 4 alarm tones, CC0 or CC BY only.
- [Ordering]: Linux and simulator work first; signing and the TestFlight pipeline as soon as the Xcode project builds in CI (plan 01-08, wave 4, user decision 2026-12-18); the on-device AlarmKit spike last in Phase 1. Enrollment is active as of 2026-12-17, so this is the build order, not a gate.
- [Phase 01]: 01-01: 64 cap is shared by primaries and wake-up checks; primaries win, checks fill remaining slots up to 32
- [Phase 01]: 01-01: BirdiCore resync keyed on (alarmID, fireDate, kind); window end stepped with Calendar, never seconds
- [Phase 01]: Sound check allow-list is exact (CC0-1.0, CC-BY-4.0, CC-BY-3.0); NC and ND detection only picks the error message. Audio files are found recursively so nested files fail as not listed.
- [Phase 01]: Placeholder tones default to 20 s (882 KB each); generator refuses above 25 s without --allow-long. Big-endian PCM CAF acceptance by AlarmKit is unproven until FND-07; --endianness little is the fallback.
- [Phase 01]: 01-03: settingEnabled clears a pending skip in both directions (fresh start, consistent with D-02); only one skip is pending per alarm
- [Phase 01]: 01-03: reconcile keeps flagging a rung one-time alarm for disabling even after its dismissal is recorded, so a crash between record and disable heals on replay
- [Phase 01]: AudioConfig encodes a nil preAlarmSoundID as explicit null so 'no pre-alarm sound' survives a round trip
- [Phase 01]: ChallengeType decodes any unrecognized or non-string value as .shake; SoundCatalog drops malformed entries instead of failing the manifest
- [Phase 01]: 01-05: Public repo dekay7/birdi with default branch main; bundle IDs org.kapadia.birdi, .widgets, .watchkitapp; Team ID 2H4UTGBF2M; CI on every push and PR
- [Phase 01]: 01-05: gsd/phase-01 HEAD pushed to origin main via ci-verify.sh --main; local upstream not set; local master is an ancestor of origin/main so rename after Phase 1 is safe
- [Phase 01]: ci-macos.yml runs on every push and PR with no paths filter; BirdiTests depends on BirdiCore directly to decode sounds.json
- [Phase 01]: 01-10: AlarmDisplay.compactTitle added in BirdiCore so the 8-Character emoji-safe compact title is Linux tested; StandBy layout uses isActivityFullscreen (compiled on Xcode 26)
- [Phase 01]: App Store Connect record is named 'Birdi Sleep'; deploy Team API key escalated to Admin after a cloud signing permission error (user approved, old key revoked)
- [Phase 01]: Plan 01-07: WakeAlarm configs stored as JSON Data blobs with typed accessors (user chose json-blob); unknown stored challenge raw value reads as .shake; WakeRecord.matching is the upsert lookup because the store never merges rows
- [Phase 01]: AlarmScheduler resyncAll is single-flight: overlapping calls coalesce into one follow-up pass (passCount exposed for tests)
- [Phase 01]: Orphan cleanup runs before new alarms are scheduled so orphans do not hold slots under AlarmKit's limit
- [Phase 01]: Ring-toggle-off check runs before the authorization check; alerting alarms are never cancelled on any path
- [Phase 01]: BirdiWidgets depends on BirdiCore directly because BirdiShared builds as a dynamic package framework once the test target uses it
- [Phase 01]: AlarmKitEngine uses the stopButton alert initializer on iOS 26.0 because the title-only initializer needs 26.1
- [Phase 01]: 01-11: a Wake-Up Check whose primary has already rung is kept by the resync (check on, unanswered), because desiredOccurrences only builds checks for unfired primaries and the diff would otherwise cancel it before it could ring
- [Phase 01]: 01-11: WakeRecord dismissedTime is the pass time when the app watched the alarm alert, else the fire time, since AlarmKit does not report the stop time
- [Phase 01]: 01-12: Editor Save with no change writes nothing (compared against the draft it opened with), preserving a pending skip and background changes
- [Phase 01]: 01-12: Background refresh handler submits the next request before resyncing so the daily chain survives a cut-short run
- [Phase 01]: 01-12: AppServices keeps the recorder alive, falls back to in-memory storage with a Home banner if SwiftData fails, and a hosted XCTest run uses fake services
- [Phase 01]: Plan 01-15: lab alarm IDs are registered before they are scheduled (and removed on failure), so a resync triggered mid-probe never sees an unlisted live alarm
- [Phase 01]: Plan 01-15: limit probe reports N as probe alarms plus lab alarms already held, so the logged total is what AlarmKit really held when it refused
- [Phase 01]: Plan 01-15: AlarmKit Lab is built but not reachable; plan 01-13 must add the Settings row and set scheduler.orphanExclusions from the same LabRegistry/UserDefaults
- [Phase 01]: AppServices keeps the engine and builds the AlarmKit Lab through makeAlarmKitLab(); the lab registry and scheduler.orphanExclusions share one set of defaults
- [Phase 01]: Settings toggle writes the value synchronously then runs applyRingSetting, which always resyncs with reason settingsChange; rapid toggles coalesce through single-flight resyncAll
- [Phase 01]: Bedside Mode note (DEC-03) is the Audio footer, with a one-line version under Sunrise; Sunrise and Audio edit only the editor draft
- [Phase 01]: 01-14: a failed Wake-Up Check notification add cancels the paired check alarm directly and does not resync at once; afterResync runs inside the pass, so waiting on resyncAll would deadlock and a fire-and-forget resync would loop. The next pass retries the pair
- [Phase 01]: 01-14: every lifecycle resync and confirm read the notification permission first, because a background refresh or an I'm up tap can start a fresh process where includeWakeUpChecks is false and a pass would cancel every check alarm
- [Phase 01]: 01-14: AppDelegate owns the services graph and lifecycle and registers the notification delegate before the first scene; the delegate reads a Sendable payload and never takes an AlarmKit ID from it
- [Phase 01]: Notification delegate methods are the completion-handler forms and call UIKit's completion from a main-actor Task, once on every path (supersedes the 01-14 async decision); guard 8 in check_guards.sh rejects the async form
- [Phase 01]: Time zone notice lists only alarms whose next ring moves to a different calendar day (user decision); the last seen zone is stored first so repeated checks are idempotent, and the notification post is its own task that no resync awaits
- [Phase 01]: 01-18: one BirdiCore rule (activeWakeUpChecks) decides the full-screen Are you up prompt; a notification tap keeps no state and only re-runs the rule; the window is the notification time to the follow-up time (widening is one comparison)
- [Phase 01]: 01-18: start and end timers through an injected sleeper keep the prompt in step with the clock while Birdi is open (orchestrator and user direction)
- [Phase 01]: Resync passes gate on every input they cannot trust: a failed store open, saved-alarm read or AlarmKit read ends the pass untouched and shows a paused banner at top priority (CR-01, WR-02)
- [Phase 01]: Deploy runs only from main and only after the guards and BirdiCore tests; the real dispatch boundary is a GitHub Environment limited to main, a repository setting the owner has not made (WR-06)
- [Phase 01]: 01-20: Not yet only dismisses the notification (not a snooze); previews live in Settings, Diagnostics, Previews and tests and are marked by a fixed sentinel alarm ID routed before every real branch; platform limit on time zone wake-ups recorded, not fixed
- [Phase 02]: Bedside recovery keeps the saved brightness when no foreground screen exists, and start() restores a leftover value before saving a new one
- [Phase 02]: Next Alarm card Bedside button uses .bordered with moon.stars (UI-SPEC) over the plan's bordered-prominent
- [Phase 02]: Credits are generated from sounds.json at run time and only an https source with a host becomes a link
- [Phase 02]: Settings order is This Device, Bedside Mode, About, Diagnostics; SUN-03 met by keeping HomeKit rows out of the editor
- [Phase 02]: User dropped light_wind, bright_birdsong and rising_tone; ship 5 loops and 2 tones (crisp_chime, soft_bell kept as generated)
- [Phase 02]: Loop start times chosen by loudness/transient analysis; originals stay untracked in audio-final/
- [Phase 02]: 02-04: ClockDrift guarantees consecutive minutes differ by construction (even minutes inner half of the disc, odd minutes outer half)
- [Phase 02]: 02-04: Start Bedside Mode is disabled only when alarm permission is denied or Ring Alarms on This Device is off
- [Phase 02]: 02-05: ringingAlarmID and bedsideTargetID hold AlarmKit ids (what the live stream carries), matching plan 02-08's alarmKitID route
- [Phase 02]: 02-05: RingTracker ends a target that vanishes at or after its fire date without ever alerting, exactly once, so a missed alerting update cannot strand Bedside Mode
- [Phase 02]: Library is 5 loops and 2 tones; morning_forest built at -24.5 LUFS because its source is very quiet
- [Phase 02]: 02-07: light commands depend on sunrise.isEnabled only (not useScreenSunrise); only the clock digits fade at ramp start so the reveal lines stay readable on the wash
- [Phase 02]: The Bedside cover keeps one constant item identity so Bedside Mode and the Active Alarm crossfade in place
- [Phase 02]: When a ring ends and the Bedside session is still running, the route returns to .bedside instead of nil
- [Phase 02]: A system dismissal of the cover ends Bedside Mode and clears an Active Alarm route (coverDismissed)
- [Phase 02]: Known limitation: with two alarms ringing at once the Active Alarm view shows and stops only one; AlarmKit's alert covers the other
- [Phase 02]: 02-09: the tick loop lands a tick on the alarm time and the player ramps to silence itself; one second ticks gave no audible fade
- [Phase 02]: 02-09: another alarm's ring stops the pre-alarm sound and it returns once that ring is over; USB-C earphones count as wired headphones
- [Phase 02]: 02-09: known gap, a call outside the sound's window (or with no pre-alarm sound) that takes Birdi to the background still ends Bedside Mode
- [Phase 02]: 02-10: the battery is monitored only during a Bedside session and for the one read before entry, because iOS reports level -1 with monitoring off
- [Phase 02]: 02-10: Bedside Mode ends with the alarm-changed notice only for an occurrence that had been scheduled, and the check is skipped while a resync is running
- [Phase 02]: 02-11: the saved brightness is deleted only after a write made in the foreground; .active and launch finish the restore (D-23)
- [Phase 02]: 02-11: a saved value that is not yet confirmed wins over the current reading on enter and resume, so the dimmed value is never saved as the person's
- [Phase 02]: 02-12: an active call, or an interrupted sound, suspends Bedside Mode in the background; isAudioInterrupted stays for interruptions that are not calls (D-24)
- [Phase 02]: 02-12: CallKit is imported only in CallObserver.swift and only one Bool leaves it; the mainland China App Store limit is in PROJECT.md
- [Phase 02]: 02-13: Birdi writes the saved brightness on .inactive, call or no call, and writes none of its own until the scene is active again (D-23 amended 2026-12-24)
- [Phase 02]: 02-13: lending changes the brightness only; the saved value and the auto-lock setting stay as they are
- [Phase 02]: 02-14: the Active Alarm shows in a window of its own above sheets, covers and alerts; nothing underneath is closed (D-25)
- [Phase 02]: 02-14: a system dismissal of the Bedside cover ends Bedside Mode only; the Active Alarm closes by Slide to Wake or when the ring ends
- [Phase 02]: 02-15: during a call the pre-alarm sound uses .playback with .mixWithOthers and no speaker override; if iOS refuses, it pauses and resumes as before (D-16 amended 2026-12-24)
- [Phase 02]: 02-15: Birdi holds the sound when it is suspended and gives the audio session back; after three interruptions in one call it waits for the call to end
- [Phase 03]: 03-10: a primary or check refused at the AlarmKit limit evicts the latest backup of a chain that has not started
- [Phase 03]: 03-10: the check alarm carries the challenge flag only while the scheduler has a record store
- [Phase 03]: 03-11: opening a saved Mantra alarm with microphone access downloads a missing speech model
- [Phase 03]: 03-12: records that cannot be read are never written over at finishing; the shown challenge still ends

### Pending Todos

None yet.

### Blockers/Concerns

- **Apple Developer enrollment is active (confirmed by the user 2026-12-17); no longer a blocker.** FND-05, FND-06 and FND-07 are ordinary Phase 1 work: the deploy pipeline in plan 01-08 (wave 4) and the device spike in plan 01-16 (last). Phase 1 cannot close until those three are done. Source: INGEST-CONFLICTS.md warning, now resolved.
- Authoring is on Linux with no Xcode. Only BirdiCore can be tested locally with `swift test`. Everything else is verified by GitHub Actions macOS runners, and the Intel MacBook Air (Sonoma 14.8.9) cannot run Xcode 26, so device installs go through TestFlight.
- Phase 1 is the largest phase (32 requirements). Handle it by plan ordering, not by splitting.
- Open questions for the Phase 1 device spike: AlarmKit custom tone format, length and location limits, and whether a foreground alarm banner appears.
- Open questions for Phase 3: Mantra (SpeechAnalyzer/SpeechTranscriber) permissions and Photo Hunt label validation with Vision `ClassifyImageRequest`.

## Deferred Items

Items acknowledged and deferred at milestone close, most recent first:

None yet.

## Session Continuity

Last session: 2026-12-26T22:04:49.382Z
Stopped at: Completed 03-12-PLAN.md
Resume file: None

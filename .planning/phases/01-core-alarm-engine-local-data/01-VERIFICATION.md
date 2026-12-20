---
phase: 01-core-alarm-engine-local-data
verified: 2026-12-19T12:00:00Z
status: human_needed
score: 4/5 must-haves verified
covered_files:
  - ".github/workflows/ci-linux.yml"
  - ".github/workflows/ci-macos.yml"
  - ".github/workflows/deploy.yml"
  - ".gitignore"
  - ".planning/phases/01-core-alarm-engine-local-data/01-01-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-01-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-02-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-02-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-03-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-03-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-04-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-04-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-05-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-05-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-06-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-06-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-07-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-07-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-08-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-08-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-09-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-09-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-10-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-10-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-11-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-11-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-12-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-12-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-13-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-13-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-14-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-14-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-15-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-15-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-16-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-16-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-17-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-17-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-18-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-18-SUMMARY.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-19-PLAN.md"
  - ".planning/phases/01-core-alarm-engine-local-data/01-19-SUMMARY.md"
  - "Birdi/App/AppDelegate.swift"
  - "Birdi/App/AppLifecycle.swift"
  - "Birdi/App/AppServices.swift"
  - "Birdi/App/BirdiApp.swift"
  - "Birdi/Resources/Sounds/sounds.json"
  - "Birdi/Services/AlarmEngine.swift"
  - "Birdi/Services/AlarmEventRecorder.swift"
  - "Birdi/Services/AlarmKitEngine.swift"
  - "Birdi/Services/AlarmLibrary+Actions.swift"
  - "Birdi/Services/AlarmLibrary.swift"
  - "Birdi/Services/AlarmScheduler.swift"
  - "Birdi/Services/TimeZoneChangeCoordinator.swift"
  - "Birdi/Services/WakeUpCheckCoordinator.swift"
  - "Birdi/Services/WakeUpPromptCoordinator.swift"
  - "Birdi/Views/Editor/AlarmEditorView.swift"
  - "Birdi/Views/Editor/WakeUpCheckSection.swift"
  - "Birdi/Views/Home/AlarmsHomeView.swift"
  - "Birdi/Views/Home/NextAlarmCard.swift"
  - "Birdi/Views/Home/ScheduleStatusBanner.swift"
  - "Birdi/Views/Settings/SettingsView.swift"
  - "BirdiTests/NotificationDelegateTests.swift"
  - "BirdiWidgets/AlarmLiveActivity.swift"
  - "Packages/BirdiCore/Sources/BirdiCore/AlarmActions.swift"
  - "Packages/BirdiCore/Sources/BirdiCore/OccurrenceCalculator.swift"
  - "Packages/BirdiCore/Sources/BirdiCore/Resync.swift"
  - "Packages/BirdiCore/Sources/BirdiCore/ScheduleStatus.swift"
  - "Packages/BirdiCore/Sources/BirdiCore/WakeUpPrompt.swift"
  - "project.yml"
  - "scripts/check_guards.sh"
  - "scripts/check_sounds.py"
covered_digest: "v4:sha256:af16f4b5925521ccc6dc38eccba90daeae816ef63ed5e7c45a33b0702fda7491"
behavior_unverified: 1
human_verification_resolution: "All 7 human items are result: skipped in 01-UAT.md (reason: deferred by the user when closing Phase 1; re-check on a later build). Skipped is not passed: 0 of 7 verified, 7 of 7 skipped by user decision, none failed."
overrides_applied: 0
behavior_unverified_items:
  - truth: "Success criterion 5: after a time zone change and after several days without opening the app, alarms still ring at the correct local time"
    test: "(a) Set a weekday alarm, do not open Birdi for 3 or more days, and confirm it rings each morning. (b) Set a one-time alarm about 10 minutes ahead, change the zone to one whose clock has NOT yet passed the alarm time, open Birdi, and confirm it rings at that wall-clock time in the new zone. (c) Restart the phone with an alarm pending and confirm it still rings."
    expected: "Each alarm rings at its chosen local wall-clock time without Birdi having been opened (a, c), and at the same wall-clock time in the new zone (b)."
    why_human: "Needs real time passing, a real AlarmKit alarm and a real zone change on a device. The code is present and wired (rolling 14-day window, BGAppRefresh, launch/foreground/zone/day triggers) and BirdiCore DST tests pass, but no test or device run exercised the unopened-days or ring-in-new-zone behavior. The user chose to skip the multi-day check on 2026-12-19."
known_gaps:
  - id: WR-01
    summary: "A time zone change silently drops a pending Skip Next and an I'm Up, because their identity is an absolute instant"
    severity: warning
    status: deferred by user decision (01-19), still open
  - id: WR-03
    summary: "AlarmScheduler holds WakeAlarm model objects across await points; an alarm deleted mid-pass can be read after deletion"
    severity: warning
    status: deferred
  - id: WR-04
    summary: "I'm Up on a one-time alarm also drops its Wake-Up Check (a repeating alarm keeps it)"
    severity: warning
    status: deferred
  - id: WR-05
    summary: "The AlarmKit Lab ships in release builds (Settings > Diagnostics) and can leave up to 200 probe alarms if killed mid-probe"
    severity: warning
    status: deferred
  - id: WR-08
    summary: "A time zone change is noticed only when the app next runs (platform limit), so alarms stay at the old instants until Birdi is opened or the daily refresh runs"
    severity: warning
    status: deferred
  - id: IN-01..IN-07
    summary: "No job timeouts and a floating swift:6.2 tag in ci-linux; Wake-Up Check toggle hidden (cannot be turned off) while notifications are denied; setRingAlarmsOnThisDevice test-only duplicate; unreachable notAuthorized branch; dead code; test env branch and force-unwraps; about 4.5 MB of spike audio in the release bundle"
    severity: info
    status: deferred
human_verification:
  - test: "Success criterion 5 unopened-app check: weekday alarm, Birdi not opened for 3 or more days"
    expected: "Alarm rings every morning at the chosen time"
    why_human: "Needs days of real time on a device."
    resolution: "skipped by user decision (01-UAT.md test 1); not verified"
  - test: "Success criterion 5 ring in the new zone: change the zone to one whose clock has not passed the alarm time, open Birdi, wait"
    expected: "Alarm rings at the same wall-clock time in the new zone"
    why_human: "Device spike showed only that the Next Alarm card keeps the wall-clock time; a ring in the new zone was never observed."
    resolution: "skipped by user decision (01-UAT.md test 2); not verified"
  - test: "Reboot with a pending alarm"
    expected: "Alarm still rings"
    why_human: "Reboot was not tested on the device."
    resolution: "skipped by user decision (01-UAT.md test 3); not verified"
  - test: "Tap 'I'm up' on the Wake-Up Check notification itself (app closed, backgrounded, open)"
    expected: "Follow-up alarm stays quiet and the check is recorded as passed"
    why_human: "The on-device spike confirmed the in-app prompt button and the notification tap, but never the notification's own 'I'm up' action. The path is covered by app tests in CI only."
    resolution: "skipped by user decision (01-UAT.md test 4); not verified"
  - test: "Wake-Up Check prompt: largest text size, VoiceOver, and the follow-up alarm's own alert appearing over an open prompt"
    expected: "Prompt is readable and operable; the alarm alert is not hidden by the prompt"
    why_human: "Visual and accessibility behavior; not reported in the spike."
    resolution: "skipped by user decision (01-UAT.md test 5); not verified"
  - test: "Time zone notice: banner dismiss, no duplicate notice when Birdi is reopened, and the notice staying in Notification Center after its banner goes (build 7 fix, commit 3476d4b)"
    expected: "Dismissed notice stays dismissed; reopening does not repeat it; the notice is still listed in Notification Center"
    why_human: "Not reported in the spike. The Notification Center behavior is covered by an app test of the delegate options in CI, but build 7 has not been reported back from the device."
    resolution: "skipped by user decision (01-UAT.md test 6). Note: the UAT row covers only banner dismiss and no duplicate on reopen; the Notification Center part of this item has no UAT row and is also not verified"
  - test: "Deploy gate, manual dispatch from a non-main branch (optional, one run)"
    expected: "All three jobs skipped, no secret read"
    why_human: "The gate has now been seen working on a real push to main (deploy run 50466470514: guards and core finished before testflight started). A dispatch from a non-main branch is still not run, and must not be run by the verifier."
    resolution: "skipped by user decision (01-UAT.md test 7); not verified"

---

# Phase 1: Core Alarm Engine & Local Data Verification Report

**Phase Goal:** The user can set one-time and repeating alarms that ring at the correct wall-clock time, skip a single day, wake up early, and optionally confirm they are awake, all backed by a Linux-tested scheduling core and a CI pipeline that ships signed builds to TestFlight.
**Verified:** 2026-12-19
**Status:** human_needed (all 7 human items skipped by user decision, none verified)
**Re-verification:** Yes, second refresh after commit bd8066c (the user resolved every human item in `01-UAT.md` as skipped). Findings that still hold were kept; only the items below changed.

Branch `gsd/phase-01`, HEAD `bd8066c`. `git diff --name-only a3a2106 HEAD` lists only two files, both under `.planning/`: `01-UAT.md` and `01-VERIFICATION.md`. No source, script, workflow or test file changed, so every code, test and CI finding below carries over unchanged. The fingerprint was recomputed over the same covered files and the digest is identical; `01-UAT.md` is not part of the covered set (the fingerprint verb adds only the phase's PLAN and SUMMARY files, and adding the UAT file by hand changes the digest, so I left it out to match the previous report). Since the first report, source changed in one line only: `Birdi/Views/Editor/WakeUpCheckSection.swift` (commit `a3a2106`, the Wake-Up Check footer). `git diff --stat 136d2d3 HEAD` over `Packages Birdi BirdiWidgets BirdiTests project.yml scripts .github` shows just that file. The Linux core, scripts, guards and workflows are unchanged since the first report.

**What changed since the first report:**

- Footer copy mismatch is closed. The footer now reads "A few minutes after the alarm time, Birdi asks if you are up. If you do not answer, a follow-up alarm rings a minute later." (`WakeUpCheckSection.swift:34`), which matches the timing in CHK-02 and the prompt window.
- macOS CI run 50465550533 passed (`ci-macos`, job `ios`) on snapshot `d0f3bfe`. `git diff --stat d0f3bfe a3a2106` is empty, so that tree is byte-identical to `a3a2106`. The run before it, 50464474443 (242 app tests), was on `4592b40`, which differs only by that one footer line and planning docs. The `ci-macos` run on `main` at `a3a2106` (50466470541) was still in progress when I checked; I did not rely on it.
- The gated deploy ran for real. Deploy run 50466470514, push to `main`, head `a3a2106`, conclusion success. From `gh run view --json jobs`: `guards` finished 08:40:36, `core` finished 08:41:41, `testflight` started 08:41:44 and finished 08:44:54, with Archive, "Check build and version numbers" and "Export and upload to TestFlight" all successful. TestFlight build 7 was uploaded (the upload step succeeded; I did not look at App Store Connect).
- Notification fix `3476d4b`: `AppDelegate.swift:103` now answers `willPresent` with `[.banner, .list, .sound]`, and `NotificationDelegateTests.swift:322` asserts exactly that. It is in build 7 and in the CI trees above. It was already in the first report's tree; the first report did not call it out.
- `01-UAT.md` now records all 7 human items as `result: skipped` with `reason: deferred by the user when closing Phase 1; re-check on a later build` (commit `bd8066c`; summary: passed 0, issues 0, pending 0, skipped 7, blocked 0). This is the user's decision to close Phase 1 with the device checks deferred. It is not a pass: nothing was observed, so no human item moved to verified and the score is unchanged. `node gsd-tools.cjs phase uat-passed 01 --uat-only` returns `passed: false`, with all 7 rows listed as blockers (`passing: false`), because that predicate requires at least one passed check and treats a skipped row as not passing.

## Goal Achievement

### Observable Truths (ROADMAP success criteria)

| # | Truth | Status | Evidence |
| - | ----- | ------ | -------- |
| 1 | Create, edit, enable/disable and delete one-time and repeating alarms from Alarms Home; Next Alarm card shows next ring and sunrise start; empty list shows mascot placeholder; denied permission shows a banner | VERIFIED | `AlarmsHomeView` (list, add, edit sheet, swipe delete, empty state), `NextAlarmCard` (`timeText`, `sunriseText`, Skip/Undo/I'm Up), `EmptyAlarmsView` (SF Symbol bird stand-in, per HOME-03), `ScheduleStatusBanner` -> BirdiCore `scheduleStatus` with denied message and Open Settings button. `AlarmLibrary` requests authorization at first save (`AlarmLibrary.swift:33`). Backed by CI app tests and BirdiCore `ScheduleStatusTests`. |
| 2 | Skip Next skips one day (one-time alarm is disabled instead); I'm Up in the sunrise window cancels that day's ring; Wake-Up Check "Are you up?" with "I'm up" on notification or on the full-screen prompt stops the follow-up, ignoring it lets the alarm ring 60 s later | VERIFIED (with human items) | BirdiCore `skipNext`, `canSkipNext`, `isImUpAvailable`, `wakeUpCheckTimes` (offset 60 s), `activeWakeUpChecks` (window from ring to follow-up). `AlarmLibrary+Actions`, `WakeUpCheckCoordinator.confirm`, `WakeUpPromptCoordinator`, `AppDelegate.handle`. Device (build 3-6, user notes): Skip and Undo pass, I'm Up pass, prompt "I'm up" pass, prompt survives cleared notification and Focus, prompt gone after follow-up rings. Not seen on device: the notification's own "I'm up" button (see human items). |
| 3 | `swift test` on Linux passes for BirdiCore (DST, 14-day window, skip, Wake-Up Check timing); GitHub Actions on every push generates the project, builds all targets, runs tests, fails on NC/ND license, missing file or unlisted sound | VERIFIED | Ran `bash scripts/swift-test-core.sh`: **215 tests in 16 suites passed** (matches the reported 215). DST tests present (`springForwardNewYork`, `fallBackNewYorkFiresOnce`, Sydney); window tests in `ResyncTests`. Ran `python3 -m unittest discover -s scripts -p 'test_*.py'`: 56 tests OK. `python3 scripts/check_sounds.py`: `sounds.json OK: 8 sounds` (all CC0-1.0). `ci-macos.yml` runs xcodegen, sound check, guards, target/scheme check, BirdiCore and BirdiShared tests, app build and test with zero-test guards, Info.plist checks, on every push and PR. macOS CI run 50465550533 (tree identical to `a3a2106`) and the earlier run 50464474443 (242 app tests, 0 failures), plus Linux run 50464415513, are green; I did not re-run them (I re-counted 242 `func test` in `BirdiTests`, equal to the reported count). |
| 4 | A signed TestFlight build from the CI deploy workflow installs on the iPhone; an alarm set in it rings at the chosen time with the chosen bundled tone while closed and locked, showing the BirdiWidgets Lock Screen alert | VERIFIED | `deploy.yml` archives signed with the API key, number = run number (checked in-file), uploads via `exportArchive`. Device: builds 3 to 6 installed (deploy run 50368732608 for build 3); SC4 test "SC4" alarm rang at the chosen minute, played Soft Bell, Lock Screen showed "SC4" (01-SPIKE.md, user note). `AlarmLiveActivity` renders the metadata. |
| 5 | After a time zone change, and after several days without opening the app, alarms still ring at the correct local time; the spike recorded AlarmKit's tone format, length and location limits and the foreground banner behavior | PARTIAL, PRESENT_BEHAVIOR_UNVERIFIED (device checks skipped by user decision, still unverified) | Recorded and confirmed: tone format (big/little-endian CAF, PCM WAV, AAC m4a ring; extension required in `named()`), length (20 s file looped past 30 s, no cut-off seen), location (bundle root works), foreground banner (small banner, not full-screen), alarm limit (none up to 200), force-quit alarm still rings. Time zone: Next Alarm card kept the wall-clock time and the notice (banner and notification) worked. NOT confirmed: a ring at the new wall-clock time; 3+ days unopened; reboot. All three are UAT tests 1 to 3, skipped by the user's decision when closing the phase. Code is present and wired (`AppLifecycle` zone/day/foreground triggers, BGAppRefresh every ~12 h, 14-day `.fixed` window), so this is not FAILED, but no test or device run exercises it. |

**Score:** 4/5 truths verified (1 present, behavior-unverified).

### Plan-level must-haves from the gap-closure plans (spot checked, not counted in the score)

| Truth | Status | Evidence |
| ----- | ------ | -------- |
| CR-01: a failed store open, a failed saved-alarm read or a failed AlarmKit read ends the pass with nothing cancelled, scheduled, swept or saved | VERIFIED | `AlarmScheduler.runPass`: `guard savedAlarmsAvailable else { return }` before the ring-off branch; `readAlarms()` throws -> `setLastPause(.fetchFailed)`; `engine.readLiveAlarms()` throws -> `.alarmKitReadFailed`; `AppServices.make` passes `savedAlarmsAvailable: storageProblem == nil`. Guard 11 forbids `(try? read) ?? []` in the scheduler and engine. `BirdiTests/ResyncSafetyTests.swift` exists. Its pass result comes from the reported CI run. |
| WR-06: deploy gated on checks and on main | VERIFIED (partly) | `deploy.yml`: `guards` and `core` jobs, `testflight` has `needs: [guards, core]`, every job `if: github.ref == 'refs/heads/main'`, no pull_request trigger, guard 10 enforces it. Now also seen on a real push: deploy run 50466470514 on `main` at `a3a2106` ran `guards` and `core` to success before `testflight` started, then uploaded build 7. Limits: the macOS app tests are not a prerequisite (only guards and BirdiCore), and no GitHub Environment holds the secrets (stated in the file's own comment). A dispatch from a non-main branch was not run. |
| WR-07: private folders ignored by the tracked `.gitignore` | VERIFIED | `.gitignore` lines 23-24; `git ls-files` shows no path under `feedback/` or `tmp-images/`; `git check-ignore -v` reports `.gitignore:23` and `:24`. Contents of both folders were not read. Guard 9 enforces it. |
| 60 s offset, prompt window from ring to follow-up, full-screen prompt, "Not yet" without re-asking in the session | VERIFIED | `WakeUpCheckTiming.alarmOffsetSeconds = 60`; `activeWakeUpChecks` uses `originalFireDate <= now < followUpAt`; `WakeUpPromptCoordinator.notYet` / `snoozed` cleared only on background. Matches REQUIREMENTS.md CHK-02 and ROADMAP SC2. |

### Required Artifacts

| Artifact | Expected | Status | Details |
| -------- | -------- | ------ | ------- |
| `Packages/BirdiCore/**` | Pure Swift scheduling core | VERIFIED | Guard 1 (Foundation only) passes; 215 tests pass on Linux |
| `Packages/BirdiShared/**` | Versioned models, metadata, service protocols | VERIFIED | `BirdiSchemaV1`, `BirdiAlarmMetadata`, `LightControlService`, `WeatherProvider` present; 28 tests; run in macOS CI |
| `project.yml`, `Configs/Identity.xcconfig` | XcodeGen spec, IDs | VERIFIED | Targets Birdi, BirdiWidgets, BirdiTests; no `.pbxproj` tracked (guard 7) |
| `Birdi/Resources/Sounds/sounds.json` + 8 audio files | Manifest with license | VERIFIED | `check_sounds.py` OK; 4 product tones + 4 spike files, all CC0-1.0 |
| `Birdi/Services/*`, `Birdi/App/*`, `Birdi/Views/*` | Engine, scheduler, library, UI | VERIFIED | Read in full for the scheduler, lifecycle, services, prompt and check coordinators; all substantive and wired from `BirdiApp` / `AppServices.make` |
| `BirdiWidgets/*` | Lock Screen / Island / StandBy presentation | VERIFIED | `AlarmLiveActivity` + views; device showed the label |
| `.github/workflows/{ci-linux,ci-macos,deploy}.yml` | CI and deploy | VERIFIED | Read in full |
| `scripts/check_guards.sh` | 11 guards | VERIFIED | Ran: `guards OK` |

### Key Link Verification

| From | To | Via | Status | Details |
| ---- | -- | --- | ------ | ------- |
| `BirdiApp` `.task` | `AlarmScheduler.resyncAll(.launch)` | `lifecycle.start()`, `startObserving()` | WIRED | Launch, foreground (`handleScenePhase`), `NSSystemTimeZoneDidChange`, `NSCalendarDayChanged`, BGAppRefresh all reach `resync` |
| `AppServices.make` | scheduler store gate | `savedAlarmsAvailable: storageProblem == nil` | WIRED | |
| Scheduler pass | `WakeUpCheckCoordinator.sync` and `WakeUpPromptCoordinator.evaluate` | `afterResync` closure | WIRED | |
| `AppDelegate.didReceive` | `WakeUpCheckCoordinator.confirm` / `WakeUpPromptCoordinator.notificationTapped` | `deliver` -> `handle` | WIRED | Completion-handler form, guard 8 |
| `AlarmEventRecorder.handle` | `WakeRecord`, `wakeUpCheckPassed = false`, one-time disable | `scheduler.eventHandler` via `install` | WIRED | |
| `NextAlarmCard` | `AlarmLibrary.skipNext / undoSkip / imUp` | button actions | WIRED | |
| `ScheduleStatusBanner` | `scheduleStatus(pause:...)` | `AlarmsHomeView` safe-area inset | WIRED | |

### Data-Flow Trace (Level 4)

| Artifact | Data | Source | Real data | Status |
| -------- | ---- | ------ | --------- | ------ |
| `NextAlarmCard` | next alarm, sunrise, skipped | `@Query` `WakeAlarm` -> BirdiCore `NextAlarmSummary`, recorder `handledOccurrences()` | Yes (SwiftData rows) | FLOWING |
| `ScheduleStatusBanner` | pause / auth / lastIssue | `AlarmScheduler` state set in `runPass` | Yes | FLOWING |
| `WakeUpPromptView` | `current` prompt | `activeWakeUpChecks` over store entries, specs, handled records | Yes | FLOWING |

### Behavioral Spot-Checks

| Behavior | Command | Result | Status |
| -------- | ------- | ------ | ------ |
| BirdiCore tests | `bash scripts/swift-test-core.sh` | 215 tests in 16 suites passed | PASS |
| Repo guards | `bash scripts/check_guards.sh` | `guards OK` | PASS |
| Sound manifest and license check | `python3 scripts/check_sounds.py` | `sounds.json OK: 8 sounds` | PASS |
| Script unit tests | `python3 -m unittest discover -s scripts -p 'test_*.py'` | 56 tests OK | PASS |
| App tests (242) | not run (macOS only) | green in CI run 50465550533 (identical tree to `a3a2106`) and 50464474443; `func test` count in `BirdiTests` is 242 | SKIPPED, relied on CI |
| Foreground notification options | read `AppDelegate.swift:97-103` and `NotificationDelegateTests.swift:322` | `[.banner, .list, .sound]` in both | PASS (by reading) |
| Repo guards, re-run after the footer change | `bash scripts/check_guards.sh` | `guards OK` | PASS |

### Probe Execution

No `probe-*.sh` scripts are declared or present. Not applicable.

### Requirements Coverage

All 32 Phase 1 IDs from ROADMAP / REQUIREMENTS.md are claimed by at least one PLAN frontmatter. No orphans. Each is marked `[x]` in REQUIREMENTS.md.

| Requirement | Source Plan(s) | Status | Evidence |
| ----------- | -------------- | ------ | -------- |
| FND-01 | 01-06 | SATISFIED | `project.yml`; guard 7; CI target check |
| FND-02 | 01-01 | SATISFIED | 215 Linux tests, guard 1 |
| FND-03 | 01-05, 01-06, 01-19 | SATISFIED | `ci-linux.yml`, `ci-macos.yml` |
| FND-04 | 01-02, 01-04 | SATISFIED | `check_sounds.py` + 56 script tests; run in `ci-linux.yml` |
| FND-05 | 01-05, 01-08 | SATISFIED | Identity.xcconfig; builds uploaded under the bundle IDs; secrets are not in the repo (searched tracked files for key material: none) |
| FND-06 | 01-08, 01-19 | SATISFIED | `deploy.yml`; builds 3 to 6 installed on the iPhone |
| FND-07 | 01-15, 01-16 | SATISFIED | `01-SPIKE.md` records formats, length, location, foreground banner (iOS 27.2.1, not 26) |
| DATA-01, DATA-02, DATA-04, DATA-05 | 01-07 | SATISFIED | `BirdiSchemaV1`, `LightControlService`, `WeatherProvider`; BirdiShared tests |
| DATA-03 | 01-04 | SATISFIED | `Configs.swift` and `ConfigsTests` (BirdiCore) |
| DATA-06 | 01-06, 01-10 | SATISFIED | `BirdiAlarmMetadata`; widget reads it |
| SCHED-01 | 01-01 | SATISFIED | DST tests |
| SCHED-02 | 01-01, 01-09, 01-19 | SATISFIED | `.fixed` only; guard 5 |
| SCHED-03 | 01-01, 01-09, 01-12, 01-17, 01-19 | SATISFIED in code, ring in new zone not device-confirmed | `AppLifecycle` triggers |
| SCHED-04 | 01-12 | SATISFIED in code, daily background run not observed | `.backgroundTask(.appRefresh)`, 12 h request |
| SCHED-05 | 01-03, 01-11 | SATISFIED | `oneTimeAlarmIDsToDisable` in recorder |
| SCHED-06 | 01-01, 01-09, 01-19 | SATISFIED | `ScheduledOccurrenceStore` in UserDefaults |
| SCHED-07 | 01-09, 01-12, 01-19 | SATISFIED | JIT authorization, denied banner |
| ACT-01, ACT-02, ACT-03 | 01-03, 01-11, 01-13 | SATISFIED | BirdiCore rules, library, recorder; device pass for Skip/Undo and I'm Up |
| CHK-01 | 01-14 | SATISFIED | `WakeUpCheckSection` (JIT request, hidden with note when denied), `WakeUpCheckNoticesView` |
| CHK-02 | 01-01, 01-14, 01-17, 01-18 | SATISFIED (notification "I'm up" button not device-tested) | see SC2 |
| HOME-01, HOME-02, HOME-03 | 01-09, 01-12, 01-13 | SATISFIED | |
| EDIT-01, EDIT-02 | 01-04, 01-12, 01-13 | SATISFIED | Sunrise and Audio sections state "Bedside Mode, which arrives in a later update" |
| WGT-01 | 01-10 | SATISFIED | `AlarmLiveActivity`; Lock Screen label confirmed on device |
| SET-01 | 01-09, 01-13 | SATISFIED | `DeviceSettings` default `!isPad`; toggle in `SettingsView` |

REQUIREMENTS.md items still unchecked (ACT-04, SET-02..05, BED, SUN, AUD, SND, HS, BRF, WCH, PRT, SYNC, HKT, WX, POL, VAL) belong to Phases 2 to 6 and are not part of this phase.

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
| ---- | ---- | ------- | -------- | ------ |
| `Birdi/Views/Settings/SettingsView.swift` | 31-37 | AlarmKit Lab reachable in release (WR-05) | Warning | Known, deferred. Probe can leave up to 200 alarms if killed mid-run |
| `Birdi/Resources/Sounds/sounds.json` | n/a | 4 spike audio files (about 4.5 MB) in the release bundle (IN-07) | Info | Known, deferred |
| `Birdi/Views/Editor/WakeUpCheckSection.swift` | 18 | Toggle hidden when notifications denied, even if already on (IN-02) | Info | Known, deferred |
| `.github/workflows/deploy.yml` | n/a | Deploy is not gated on the macOS app tests, and secrets are not in a main-only GitHub Environment | Warning | Residual of WR-06. A change that passes BirdiCore tests and guards but fails the app tests can still be uploaded to TestFlight when pushed to main. Not listed as deferred in the review; worth a line in the next plan |
| `Birdi/Views/Editor/WakeUpCheckSection.swift` | 34 | Footer copy mismatch reported in the first report | Info | Resolved by `a3a2106`; footer now matches the timing. Removed from open findings |

Debt-marker scan (`TBD|FIXME|XXX`) was not run per file beyond the covered set; none were noticed while reading the scheduler, coordinators, workflows and guards.

**Sensitive-data scan (public repo):** no private keys, tokens, API-key literals or email addresses in tracked non-markdown files. `Configs/Identity.xcconfig` and `scripts/ExportOptions.plist` contain the Apple Team ID `2H4UTGBF2M` and bundle IDs `org.kapadia.birdi*`. These appear in every signed app and are accepted in plan 01-05 (T-01-06), but note the bundle prefix contains a surname; flag only if that is not wanted public. `feedback/` and `tmp-images/` exist locally, are untracked and ignored, and were not opened. The docs describe secrets by name only (`ASC_PRIVATE_KEY`, `ASC_KEY_ID`, `ASC_ISSUER_ID`).

### Human Verification Required

All 7 items were resolved in `01-UAT.md` as `result: skipped`, reason "deferred by the user when closing Phase 1; re-check on a later build". Skipped means not verified. None passed, none failed.

| # | Item | UAT row | Resolution |
| - | ---- | ------- | ---------- |
| 1 | **Unopened-app check (SC5)**: weekday alarm, Birdi not opened for 3 or more days. Expect it to ring each morning. | 1 | SKIPPED by user decision, not verified |
| 2 | **Ring in the new zone (SC5)**: change the zone to one whose clock has not yet passed the alarm time, open Birdi, wait. Expect a ring at the same wall-clock time. | 2 | SKIPPED by user decision, not verified |
| 3 | **Reboot**: restart with an alarm pending. Expect it to ring. | 3 | SKIPPED by user decision, not verified |
| 4 | **Notification "I'm up" button**: tap it on the "Are you up?" notification with Birdi closed, backgrounded and open. Expect the follow-up to stay quiet. | 4 | SKIPPED by user decision, not verified |
| 5 | **Prompt presentation**: largest text size, VoiceOver, and the follow-up alarm's alert appearing over an open prompt. | 5 | SKIPPED by user decision, not verified |
| 6 | **Time zone notice**: banner dismiss, no duplicate on reopen, and the notice staying in Notification Center after its banner goes (build 7 fix). | 6 | SKIPPED by user decision, not verified. The UAT row lists only banner dismiss and no duplicate on reopen; the Notification Center part has no UAT row and is equally unverified. |
| 7 | **Deploy gate**: the real-push check is done (run 50466470514). Only the optional one-run check that a dispatch from a non-main branch skips all jobs remains. | 7 | SKIPPED by user decision, not verified |

Why the status is not `passed`: the decision tree in the verifier instructions makes any human-verification item drive `human_needed`, and Success criterion 5 is a PRESENT_BEHAVIOR_UNVERIFIED truth, which "is never VERIFIED". A user decision to skip is a decision to accept the risk and close the phase; it adds no evidence. The GSD UAT predicate agrees (`phase uat-passed 01 --uat-only` returns `passed: false`, 7 blockers, skipped rows count as not passing). Closing the phase therefore needs the user's explicit acceptance of the unverified items, not a `passed` report.

### Gaps Summary

No must-have is FAILED. The phase goal is implemented and wired: the Linux core (215 tests) passes in my run, the guards and sound checks pass, and the app tests (242) are green in CI on a tree identical to `a3a2106`, and the gated TestFlight pipeline has now run for real on `main` and uploaded build 7. On a real iPhone the user confirmed the TestFlight install, an alarm ringing locked with the chosen tone and Lock Screen label, force-quit survival, Skip/Undo, I'm Up, and the Wake-Up Check prompt in its final form.

The status stays `human_needed`. On 2026-12-19 the user resolved all 7 human items in `01-UAT.md` as skipped ("deferred by the user when closing Phase 1; re-check on a later build") and chose to close Phase 1 anyway. That is a recorded decision to accept the risk, not verification: 0 of 7 items passed, 7 of 7 skipped, none failed. Success criterion 5 stays only partly evidenced: a ring at the wall-clock time in a new zone was never observed, the multi-day unopened-app run was not done, and reboot was not tested. These are `human_needed`, not failed: the code supports them but nothing has exercised them. The remaining skipped items (notification "I'm up" button, prompt text size and VoiceOver, time zone notice behavior, non-main deploy dispatch) are likewise unobserved.

Review findings deferred by the user and still open (listed in the frontmatter `known_gaps`): WR-01 (time zone change drops a pending Skip Next or I'm Up), WR-03, WR-04, WR-05, WR-08 and IN-01 to IN-07. WR-01 and WR-08 touch the phase goal ("ring at the correct wall-clock time") most directly and should be scheduled early in a later phase or a gap-closure plan. One residual not in the review's list: the deploy does not wait for the macOS app tests. The footer copy finding from the first report is closed.

Method limits: I ran only BirdiCore tests, the script tests, the sound check and the guards. App tests, CI and deploy runs (checked with `gh run view`) and device results are taken from those runs and from `01-SPIKE.md` and `01-16-SUMMARY.md`, which record the user's own notes. The device runs used iOS 27.2.1, not iOS 26.

---

_Verified: 2026-12-19_
_Verifier: Claude (gsd-verifier)_

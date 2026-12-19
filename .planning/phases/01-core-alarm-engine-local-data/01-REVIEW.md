---
phase: 01-core-alarm-engine-local-data
reviewed: 2026-12-19T00:00:00Z
depth: standard
files_reviewed: 75
files_reviewed_list:
  - .github/workflows/ci-linux.yml
  - .github/workflows/ci-macos.yml
  - .github/workflows/deploy.yml
  - .gitignore
  - Birdi/App/AppDelegate.swift
  - Birdi/App/AppLifecycle.swift
  - Birdi/App/AppServices.swift
  - Birdi/App/BirdiApp.swift
  - Birdi/Diagnostics/AlarmKitLab.swift
  - Birdi/Diagnostics/LabRegistry.swift
  - Birdi/Resources/Sounds/sounds.json
  - Birdi/Services/AlarmEngine.swift
  - Birdi/Services/AlarmEventRecorder.swift
  - Birdi/Services/AlarmKitEngine.swift
  - Birdi/Services/AlarmLibrary+Actions.swift
  - Birdi/Services/AlarmLibrary.swift
  - Birdi/Services/AlarmScheduler.swift
  - Birdi/Services/DeviceSettings.swift
  - Birdi/Services/ScheduledOccurrenceStore.swift
  - Birdi/Services/TimeZoneChangeCoordinator.swift
  - Birdi/Services/TimeZoneNoticeNotifier.swift
  - Birdi/Services/WakeUpCheckCoordinator.swift
  - Birdi/Services/WakeUpCheckNotifier.swift
  - Birdi/Services/WakeUpPromptCoordinator.swift
  - Birdi/Views/Diagnostics/AlarmKitLabView.swift
  - Birdi/Views/Editor/AlarmEditorView.swift
  - Birdi/Views/Editor/SunriseAudioSections.swift
  - Birdi/Views/Editor/WakeUpCheckSection.swift
  - Birdi/Views/Home/AlarmRowView.swift
  - Birdi/Views/Home/AlarmsHomeView.swift
  - Birdi/Views/Home/EmptyAlarmsView.swift
  - Birdi/Views/Home/NextAlarmCard.swift
  - Birdi/Views/Home/NextAlarmCardModel.swift
  - Birdi/Views/Home/ScheduleStatusBanner.swift
  - Birdi/Views/Home/TimeZoneNoticeView.swift
  - Birdi/Views/Home/WakeUpCheckNoticesView.swift
  - Birdi/Views/Home/WakeUpPromptView.swift
  - Birdi/Views/Settings/SettingsView.swift
  - BirdiWidgets/AlarmLiveActivity.swift
  - BirdiWidgets/BirdiWidgetsBundle.swift
  - BirdiWidgets/Views/AlarmIslandViews.swift
  - BirdiWidgets/Views/AlarmLockScreenView.swift
  - Configs/Identity.xcconfig
  - Packages/BirdiCore/Package.swift
  - Packages/BirdiCore/Sources/BirdiCore/AlarmActions.swift
  - Packages/BirdiCore/Sources/BirdiCore/AlarmDisplay.swift
  - Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift
  - Packages/BirdiCore/Sources/BirdiCore/AlarmListOrder.swift
  - Packages/BirdiCore/Sources/BirdiCore/AlarmSpec.swift
  - Packages/BirdiCore/Sources/BirdiCore/Configs.swift
  - Packages/BirdiCore/Sources/BirdiCore/NextAlarm.swift
  - Packages/BirdiCore/Sources/BirdiCore/Occurrence.swift
  - Packages/BirdiCore/Sources/BirdiCore/OccurrenceCalculator.swift
  - Packages/BirdiCore/Sources/BirdiCore/Reconcile.swift
  - Packages/BirdiCore/Sources/BirdiCore/Resync.swift
  - Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift
  - Packages/BirdiCore/Sources/BirdiCore/TimeZoneChange.swift
  - Packages/BirdiCore/Sources/BirdiCore/WakeUpCheckTiming.swift
  - Packages/BirdiCore/Sources/BirdiCore/WakeUpPrompt.swift
  - Packages/BirdiShared/Package.swift
  - Packages/BirdiShared/Sources/BirdiShared/BirdiShared.swift
  - Packages/BirdiShared/Sources/BirdiShared/Metadata/BirdiAlarmMetadata.swift
  - Packages/BirdiShared/Sources/BirdiShared/Models/BirdiModelContainer.swift
  - Packages/BirdiShared/Sources/BirdiShared/Models/BirdiSchemaV1.swift
  - Packages/BirdiShared/Sources/BirdiShared/Models/WakeAlarm+Mapping.swift
  - Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift
  - Packages/BirdiShared/Sources/BirdiShared/Services/WeatherProvider.swift
  - project.yml
  - scripts/ExportOptions.plist
  - scripts/check_guards.sh
  - scripts/check_sounds.py
  - scripts/ci-verify.sh
  - scripts/generate_app_icon.py
  - scripts/generate_tones.py
  - scripts/swift-test-core.sh
findings:
  critical: 1
  warning: 8
  info: 7
  total: 16
  necessity: 2
status: issues_found
---

# Phase 1: Code Review Report

**Reviewed:** 2026-12-19
**Depth:** standard
**Files Reviewed:** 75 (production sources, workflows, scripts and project config, read in full; the test files and script tests were only scanned for flaky patterns, and no test-only findings are reported)
**Status:** issues_found

## Summary

The BirdiCore rules are small, pure and mostly correct. The DST handling (`nextDate` with `.nextTime` and `.first`, elapsed-time offsets for the I'm Up and Wake-Up Check timings) holds up. The single-flight `resyncAll` has no hole. I found no committed secrets, no network or analytics code, no workflow injection through untrusted inputs, and no unsafe shell. `bash scripts/check_guards.sh` prints `guards OK`. The `ci-verify.sh` and workflow shell is sound apart from the points below.

The real risk sits in the scheduler's failure behavior. When a read fails, the app treats it as "there is no data" and then acts destructively on that. One case is a SwiftData store that fails to open. The scheduler then plans against an empty in-memory store and cancels every real AlarmKit alarm. That is CR-01. The occurrence identity (an absolute fire instant) also makes Skip Next and I'm Up silently lapse on a time zone change (WR-01). The remaining warnings are the AlarmKit Lab shipping in release, deploy gating, and local-only ignore rules for personal-data folders.

Required reading of `necessity-review.md` was done; two necessity items are listed. `cicd-review-patterns.md` exists and was applied to the workflows.

## Critical Issues

### CR-01: A failed SwiftData read or store open makes the scheduler cancel every real alarm

**File:** `Birdi/Services/AlarmScheduler.swift:362-363` (also 234, 250), `Birdi/App/AppServices.swift:100-112`, `Birdi/Views/Home/ScheduleStatusBanner.swift:52`
**Issue:** There are two ways the scheduler ends up with empty alarm data.
1. `AppServices.make` falls back to an empty in-memory container when the on-disk store cannot be opened. It sets `storageProblem` and carries on ("Never lose the ability to ring"). `AppServices.swift:106-108`.
2. `AlarmScheduler.fetchAlarms()` is `(try? modelContext.fetch(...)) ?? []`. A thrown fetch is therefore the same as "the user has no alarms".

Nothing in `runPass` checks `storageProblem` or a failed fetch. `.task` in `BirdiApp.swift` runs `resyncAll(reason: .launch)` right after launch. With `specs == []`, `desiredOccurrences` returns `[]`. `resyncPlan` then puts every future store entry in `toCancel`. The orphan loop (lines 297-304) cancels everything else live that is not alerting.

Failure scenario: the store fails to open on a launch (a transient file or migration error). The user's alarms are intact on disk but every AlarmKit alarm is cancelled. The next morning nothing rings. The banner only says "Alarms you add now will be lost when you close the app" and sits at the lowest priority, so any other banner hides it. The same destructive path runs when a fetch throws mid-session.

**Fix:** Make the pass abort without side effects whenever the data is not trustworthy.
```swift
// AlarmScheduler
private func fetchAlarms() throws -> [WakeAlarm] {
    try modelContext.fetch(FetchDescriptor<WakeAlarm>())
}

// runPass, before reconcile
guard !dataIsUnreliable else { lastIssue = .engine("storage"); return }   // true when AppServices.storageProblem != nil
var alarms: [WakeAlarm]
do { alarms = try fetchAlarms() } catch { lastIssue = .engine("fetch failed"); return }
```
Pass `storageProblem != nil` into the scheduler (or a `canMutateSchedule` flag) so the in-memory fallback never cancels or schedules. Raise the `.storage` banner to the top priority and reword it to say the saved alarms are safe and alarms are paused.

## Warnings

### WR-01: A time zone change silently drops Skip Next and I'm Up (identity is an absolute instant)

**File:** `Packages/BirdiCore/Sources/BirdiCore/Resync.swift:80-81`, `NextAlarm.swift:52-53`, `AlarmActions.swift:39`, `Birdi/Services/TimeZoneChangeCoordinator.swift:67-110`
**Issue:** `skippedOccurrence` is the absolute `Date` of the next ring in the zone at skip time. `desiredOccurrences` matches it with `skipped == primary.fireDate`. `handled.dismissedEarly` is keyed on `(alarmID, originalFireDate)` in the same way. After a zone change every occurrence is a different instant, so neither match succeeds. Nothing re-anchors the stored skip. `TimeZoneChangeCoordinator` explicitly "moves no alarm" and never touches `skippedOccurrence`.

Scenario: on Friday the user skips Monday 7:00 New York, then flies to Los Angeles. The resync schedules Monday 7:00 PT, which now rings. The Home card still shows "Skipped Mon 7:00 AM" for the old instant until it passes. Undo does nothing visible. `canSkipNext` is false ("One skip at a time"), so the user cannot skip the occurrence that will actually ring.
**Fix:** Persist the skip as wall-clock identity (the local date, hour and minute, or the weekday plus a count of occurrences), or re-anchor it in `checkForChange`. For example, when the zone changes and `skippedOccurrence != nil`, recompute it as the next occurrence in the new zone that falls on the same local calendar date, or clear it and tell the user in the zone notice.

### WR-02: AlarmKit read failure is reported as "AlarmKit holds nothing"

**File:** `Birdi/Services/AlarmKitEngine.swift:61`
**Issue:** `liveAlarms()` returns `(try? AlarmManager.shared.alarms) ?? []`. `runPass` feeds that straight into `reconcile`. If the read throws, every stored entry looks not live. Due and ringing primaries are then classed `dismissed` (false wake records and one-time alarms switched off). Future entries become `vanished` and are scheduled again under new IDs, while the old alarms still exist in AlarmKit. The result is double rings until the next orphan sweep.
**Fix:** Make `AlarmEngine.liveAlarms()` `throws`, and have `runPass` and `cancelAllForRingOff` skip the pass (with `lastIssue = .engine(...)`) on error.

### WR-03: The scheduler holds `WakeAlarm` model objects across suspension points

**File:** `Birdi/Services/AlarmScheduler.swift:234-252, 306-313, 368-395`
**Issue:** `alarms` is fetched once and `alarmsByID` is built from those `@Model` objects. The pass then suspends many times (`await engine.cancel`, `await engine.schedule` for up to 64 occurrences), and the main actor runs UI code in between. `makeRequest` reads `alarm?.label` and `alarm?.heavySleeper` from those references. If the user deletes an alarm during that window (`AlarmLibrary.delete` saves immediately), the model is invalidated. Reading a property from an invalidated SwiftData model can trap ("backing data could no longer be found"). The first-launch or first-edit pass, which schedules the most alarms, has the longest window.
**Fix:** Copy the values the request needs (label, heavy-sleeper flag, tone) into a plain struct before the first `await` in the schedule loop, and use only those copies afterwards. `AlarmSpec` already holds most of them; add `label` and `hasChallenge` to a small `AlarmSnapshot`.

### WR-04: I'm Up on a one-time alarm cancels its Wake-Up Check, unlike a repeating alarm

**File:** `Birdi/Services/AlarmLibrary+Actions.swift:62`, `Packages/BirdiCore/Sources/BirdiCore/Resync.swift:77`, `Birdi/Services/AlarmScheduler.swift:271-277`
**Issue:** The `imUp` doc says "its Wake-Up Check and every later occurrence stay scheduled." For a repeating alarm that holds: the dismissed primary still feeds `candidates`. For a one-time alarm `imUp` sets `isEnabled = false`. `desiredOccurrences` only walks `where spec.isEnabled`, so neither the primary nor its check is desired. The retention rule only protects checks with `originalFireDate <= passNow`, and at I'm Up time the original ring is still in the future. The pass therefore cancels the check.

Scenario: one-time alarm at 7:00 with a check. The user taps I'm Up at 6:45 and goes back to sleep. A repeating alarm would ask "Are you up?" at 7:05 and ring the follow-up. The one-time alarm does neither.
**Fix:** Keep the check for a one-time alarm that was dismissed early. In `desiredOccurrences`, include disabled one-time specs whose `dismissedEarly` ref exists when building the check candidates, or extend the retention rule to cover `handled.dismissedEarly` entries. Add a test for the one-time case.

### WR-05: The shipped AlarmKit Lab can leave probe alarms behind permanently, and the scheduler never cleans them

**File:** `Birdi/Diagnostics/AlarmKitLab.swift:157-209`, `Birdi/Services/AlarmScheduler.swift:296-304`, `Birdi/Views/Settings/SettingsView.swift:32`
**Issue:** The Lab is reachable from Settings in every build (no `#if DEBUG`). `probeLimit` schedules up to 200 alarms a year out and cancels them only at the end. Each ID goes into `LabRegistry` before it is scheduled, and the registry is excluded from orphan cleanup (`orphanExclusions`). If the app is killed, the phone restarts or the screen is left mid-probe, up to 200 live alarms remain. They sit in AlarmKit and in the registry. No automatic path cancels them, so they use up the shared alarm budget and the real schedule then reports `limitReached`. The view footer says "Your real alarms are left alone", which is not true while the probe runs.
**Fix:** Compile the Lab out of release builds (`#if DEBUG`), or on launch cancel and clear lab registry entries whose `scheduledFor` is more than a day away and that are not currently being probed. Also correct the footer.

### WR-06: Deploy to TestFlight is not gated on CI, and a manual dispatch from any branch runs with the signing secrets

**File:** `.github/workflows/deploy.yml:8-12`
**Issue:** `push` to `main` starts the archive and upload immediately. There is no `needs` on the tests and no check that the commit passed `ci-macos`. `scripts/ci-verify.sh --main` pushes HEAD to `main` after running only one workflow's check, so a red `ci-linux` or a skipped job can still ship. `workflow_dispatch` has no ref restriction, so anyone with write access can run the workflow file from a feature branch (where that file may be edited) with `ASC_PRIVATE_KEY` available. The header comment ("untrusted code never runs with these secrets") only holds for pull requests.
**Fix:** Put the secrets in a GitHub Environment limited to `main`, add `if: github.ref == 'refs/heads/main'` to the job, and gate the job on a passing CI run (reuse the CI workflow with `workflow_call` and `needs:`).

### WR-07: `tmp-images/` and `feedback/` are ignored only by this clone's `.git/info/exclude`, and `ci-verify.sh` publishes the whole working tree to a public remote

**File:** `.gitignore` (no entry), `scripts/ci-verify.sh:61`
**Issue:** `git check-ignore -v` shows both folders are ignored only through `.git/info/exclude`. Neither is in the committed `.gitignore`. `ci-verify.sh` runs `git add -A` on a temporary index and pushes the snapshot to `origin` (`github.com/dekay7/birdi`, a public repo) as `ci/verify-<sha>`. In any clone or machine without that local exclude, a stray `feedback/` (personal data) is pushed. The `FORBIDDEN` check covers only signing material.
**Fix:** Add `/tmp-images/` and `/feedback/` to `.gitignore`. Extend the `FORBIDDEN` pattern in `ci-verify.sh` to refuse any path under those folders.

### WR-08: A time zone change is only noticed when the app next runs, so alarms stay at the old absolute instants meanwhile

**File:** `Birdi/App/AppLifecycle.swift:60-69`, `Birdi/Services/TimeZoneChangeCoordinator.swift:15`
**Issue:** Every alarm is a fixed `Date` (DEC-01). The zone-change observer is registered only while the process is alive and only in `.task`. A suspended app gets no `NSSystemTimeZoneDidChange`, and the only other wake is the best-effort 12 hour `BGAppRefreshTask`. A user who lands in a new zone and does not open Birdi has alarms at the old instants, and no notification (your device check on 2026-12-19 showed this: the notice only appeared after opening the app). The coordinator comment acknowledges it but nothing mitigates it.
**Fix:** At minimum, show the limitation in the UI and tell users to open Birdi after travel. Consider also scheduling a local notification when the zone-change check finds it late, and a `significantTimeChange` or location-based wake if the product needs alarms to follow the traveler without opening the app.

## Info

### IN-01: `ci-linux.yml` has no job timeout and a floating container tag

**File:** `.github/workflows/ci-linux.yml:17-30`
**Issue:** Neither job sets `timeout-minutes`, so a hung `swift test` holds a runner for the 6 hour default. `container: swift:6.2` floats with the patch version.
**Fix:** Add `timeout-minutes: 15` to both jobs and pin the image by digest.

### IN-02: The editor hides the Wake-Up Check toggle while notifications are denied, so an alarm's check cannot be turned off

**File:** `Birdi/Views/Editor/WakeUpCheckSection.swift:18`
**Issue:** With `authorization == .denied` the section shows only a note. An alarm saved earlier with `wakeUpCheckEnabled = true` keeps it, and the user cannot clear it in the editor. The "did not run" notices then repeat for that alarm.
**Fix:** Keep an enabled toggle visible (or a "Turn off" button) when `draft.wakeUpCheckEnabled` is already true.

### IN-03: `AlarmScheduler.setRingAlarmsOnThisDevice` is used only by tests (necessity: phantom requirement)

**File:** `Birdi/Services/AlarmScheduler.swift:129`
**Category:** necessity
**Issue:** Settings calls `applyRingSetting` (`SettingsView.swift:9`) and `grep` finds no production caller of `setRingAlarmsOnThisDevice`. Two functions do the same job, and the tested one is not the shipped one. The `guard settings.ringAlarmsOnThisDevice != value` early return also differs from the shipped path (which always resyncs).
**Fix:** Delete one of them and point the tests at the survivor.

### IN-04: The `AlarmEngineError.notAuthorized` catch in the scheduler cannot occur with the real engine (necessity: impossible-state guard)

**File:** `Birdi/Services/AlarmScheduler.swift:323-325`
**Category:** necessity
**Issue:** Only `FakeAlarmEngine` throws `.notAuthorized` (`AlarmEngine.swift:79`). `AlarmKitEngine.schedule` maps every failure other than `.maximumLimitReached` to `.other`. If permission is revoked mid-pass the real engine therefore never reaches the `break` that stops the loop. Each remaining occurrence is tried and fails separately.
**Fix:** Map the AlarmKit authorization failure to `.notAuthorized` in `AlarmKitEngine`, or drop the case. Mapping it makes the branch meaningful.

### IN-05: Small dead code and no-op statements

**File:** `Birdi/Services/WakeUpCheckCoordinator.swift:213` (unused `pendingNotices()`), `Birdi/Diagnostics/LabRegistry.swift:18,50` (unused `defaultKey`, `clear()`), `Birdi/Services/ScheduledOccurrenceStore.swift:11` (unused `defaultKey`, and the init default duplicates the literal), `Birdi/Services/TimeZoneChangeCoordinator.swift:92` (`newCalendar.timeZone = calendar.timeZone` assigns a value to itself).
**Fix:** Remove them, or have the init default use the constant.

### IN-06: Production code branches on a test environment variable, and views force-unwrap `wakeUpChecks`

**File:** `Birdi/App/AppDelegate.swift:24`, `Birdi/Views/Editor/WakeUpCheckSection.swift:16`, `Birdi/Views/Home/WakeUpCheckNoticesView.swift:15`
**Issue:** `AppDelegate.init` swaps in fake services when `XCTestConfigurationFilePath` is set. That cannot be set on a user's device, so it is safe, but it is a test seam in the release binary. `services.wakeUpChecks!` and the `!` implicitly unwrapped properties are set inside `make`, so they are never nil today, but any future second construction path would crash views.
**Fix:** Make the properties non-optional by building the coordinators before `AppServices.init` (or use `lazy` accessors).

### IN-07: About 4.5 MB of spike audio ships in the release bundle

**File:** `Birdi/Resources/Sounds/sounds.json` (four `"kind": "spike"` entries and their files)
**Issue:** The AlarmKit Lab test tones (`spike_*.caf`, `spike_pcm_20s.wav`) are in the app target's resources in every build.
**Fix:** Move them under a `#if DEBUG` resource phase, or delete them once the lab is removed (see WR-05).

---

_Reviewed: 2026-12-19_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

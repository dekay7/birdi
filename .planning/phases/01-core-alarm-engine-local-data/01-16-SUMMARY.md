---
phase: 01-core-alarm-engine-local-data
plan: 16
subsystem: device-spike
tags: [alarmkit, testflight, spike, device-acceptance, timezone, wake-up-check, ios27]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "TestFlight deploy pipeline (01-08), the Phase 1 app (01-09 to 01-14), the AlarmKit Lab (01-15), the notification crash fix and time zone notice (01-17), the Are you up prompt (01-18)"
provides:
  - "01-SPIKE.md: measured AlarmKit tone formats, location and named() form, foreground behavior, scheduled-alarm limit, timing, force quit, with the report lines as evidence"
  - "Success criterion 4 recorded as PASS on the device"
  - "Success criterion 5 recorded as PARTIAL: card and time zone notice confirmed, ring at the new wall-clock time and the multi-day unopened check not confirmed"
  - "Device results for the Wake-Up Check notification tap (build 4), the 60 second follow-up offset, the Are you up prompt (builds 5 and 6) and the time zone notice (builds 4 to 6)"
affects: [phase-2-tone-work, phase-1-verification]

estimate:
  tokens: 40000
  raw_tokens: 40000
  tasks: 3
  confidence: low
actuals:
  tokens: 5000
  tasks: 3
  commits: 3
plan_head_before: 3615638b91a4dfb49a3054d04abed43b73dd2d62
plan_head_after: 27c050f9acb3e01b774efd2d16bc714bd937aa24

tech-stack:
  added: []
  patterns:
    - "Device results are recorded with the user's own words as evidence, and anything not reported is marked as such, never guessed"

key-files:
  created:
    - .planning/phases/01-core-alarm-engine-local-data/01-SPIKE.md
  modified: []

key-decisions:
  - "No spike decision rule (a) to (e) triggered a tone, cap or code change: the big-endian CAF rang, nothing was cut off, the probe found no limit up to 200, and named() already receives file names with their extensions"
  - "The follow-up alarm offset is 60 seconds, not 30 (user decision, commits deef606 and bf74800); the delay picker is unchanged"
  - "The Are you up prompt window starts when the alarm rings and ends when the follow-up rings (user decision 2026-12-19, commit 8de9554), because people on Do Not Disturb may not see the notification"
  - "The multi-day unopened-app check was skipped by the user's choice, so Success criterion 5 stays partly unverified and FND-07 is closed with that stated"

patterns-established: []

requirements-completed: [FND-07]

coverage:
  - id: D1
    description: "01-SPIKE.md records the measured AlarmKit tone formats, maximum length and looping, file location and named() string, foreground behavior, scheduled-alarm limit, timing, and force quit, with the report line or user note for each"
    requirement: FND-07
    verification: []
    human_judgment: true
    rationale: "The measurements are device observations by the user on TestFlight build 3. Only a person holding the phone can hear and see alarms ring."
  - id: D2
    description: "Success criterion 4: an alarm rang at the chosen minute with Soft Bell while locked, and the Lock Screen showed the label SC4"
    verification: []
    human_judgment: true
    rationale: "Device observation by the user (build 3): rang at that minute, Soft Bell, Lock Screen showed SC4."
  - id: D3
    description: "Success criterion 5 time zone part: the Next Alarm card showed the same wall-clock time after the zone change, and the time zone notice appeared as a banner and as a local notification once Birdi was opened"
    verification: []
    human_judgment: true
    rationale: "Device observation by the user (builds 3 to 6). The ring at the new wall-clock time and the multi-day unopened check were not confirmed."
  - id: D4
    description: "The Wake-Up Check notification tap no longer crashes (build 4), and the Are you up prompt works across builds 5 and 6, including with the notification cleared, after the follow-up rang and with a Focus on"
    requirement: CHK-02
    verification: []
    human_judgment: true
    rationale: "Device observation by the user. The code was tested in plans 01-17 and 01-18; this plan only records the device results."

duration: not recorded (device session 2026-12-18, closed 2026-12-19)
completed: 2026-12-19
status: complete
---

# Phase 1 Plan 16: AlarmKit device spike Summary

**The AlarmKit spike is recorded from a real iPhone (iPhone17,1, iOS 27.2.1, TestFlight builds 3 to 6): bundled CAF and WAV tones ring, a tone needs its file extension in `named()`, no scheduled-alarm limit appeared up to 200, the Lock Screen alarm shows its label, and the follow-up fixes for the notification tap crash, the Are you up prompt and the time zone notice were confirmed on the phone; only the multi-day unopened-app check was skipped.**

## Performance

- **Duration:** not recorded. The device session ran on 2026-12-18 and the last results came in on 2026-12-19.
- **Tasks:** 3 (Task 1 tracer, Task 2 device checkpoint, Task 3 record and apply)
- **Files modified:** 1 (`01-SPIKE.md`); no app code, tone or asset file changed

## Accomplishments

- `01-SPIKE.md` is finished. It has a checklist row with evidence for each RESEARCH item, a Success criterion 4 section (PASS), a Success criterion 5 section (PARTIAL), the daily-use checks, a "Decisions applied" table, and a "Still blank or open" list that says what was not verified and why.
- Measurements that matter for Phase 2 tone work: big-endian and little-endian CAF both ring with their own sound; a PCM WAV and an AAC m4a also ring; `named()` needs the file extension (without it the system default tone plays); a 20 s little-endian file looped past 30 s; the probe found no scheduled-alarm limit up to its cap of 200; force quit does not stop a pending alarm; the Lock Screen shows the alarm label.
- Success criterion 4 passed on build 3: the alarm rang at the chosen minute, played Soft Bell, and the Lock Screen showed "SC4".
- The build 3 crash on tapping the "Are you up?" notification is confirmed fixed on build 4 (plan 01-17).
- The Are you up prompt (plans 01-17 and 01-18, builds 5 and 6): "I'm up" works; "Not yet" leaves the follow-up ringing; after a user decision the window now starts when the alarm rings, and all four checks on build 6 passed, including the prompt showing after the notification was cleared and with a Focus on.
- The time zone notice (builds 4 to 6): the banner appeared, and the local notification arrived when Birdi was opened after the zone changed.
- The spike's own decision rules triggered no change to tones, caps, `WindowPolicy.standard` or `AlarmKitEngine`.

## Task Commits

1. **Task 1: Tracer, the full Phase 1 app reaches TestFlight and the spike record is opened** - `5f358c5` (docs). Build 3 was deployed from commit 3615638 (deploy run 50368732608).
2. **Task 2: Run the AlarmKit spike and the device acceptance checks** - human checkpoint, run by the user on the phone. Results first recorded in `5207b10` (docs, build 3).
3. **Task 3: Record the measurements and apply them** - `27c050f` (docs, the build 4 to 6 results and the open items). No finding triggered a code change.

**Plan metadata:** the `docs(01-16)` commit that adds this file, STATE.md, ROADMAP.md and REQUIREMENTS.md.

Note on the commit count: `git rev-list --count 3615638..HEAD` is 30 because plans 01-17 and 01-18 and the follow-up offset and prompt-window commits were made on the same branch between this plan's commits. Only the three docs commits above belong to this plan.

## Files Created/Modified

- `.planning/phases/01-core-alarm-engine-local-data/01-SPIKE.md` - the spike record

## Decisions Made

See `key-decisions`. The two user decisions (60 second offset, prompt window from the moment the alarm rings) were made after the build 3 session and are recorded in the spike's daily-use section.

## Deviations from Plan

### User decisions during the device session

**1. [User decision] The follow-up alarm offset is 60 seconds, not 30**
- **Source:** the user, relayed by the orchestrator. **Commits:** `deef606`, `bf74800`.

**2. [User decision, 2026-12-19] The Are you up prompt window starts when the alarm rings**
- **Source:** the user, who noted that people on Do Not Disturb may not see the notification. **Commit:** `8de9554`.

**3. [User decision] The multi-day unopened-app check was skipped**
- The plan's `<human-check>` for Success criterion 5 (a weekday alarm rings each morning for 3 or more days without opening Birdi) was not run, by the user's choice.

### Plan text that no longer matched

- The plan says "iOS 26 iPhone". The device runs iOS 27.2.1, so every measurement is for iOS 27 and the spike says so.
- Task 3 asks for `swift-test-core.sh`, the Python tests and CI after any app change. No file in this plan's scope changed, so none was run for this plan. Plans 01-17 and 01-18 ran them on their own changes (macOS CI run 50408820158 green on the last app tree).

**Total deviations:** 3 user decisions, no auto-fixes.
**Impact on plan:** FND-07 is closed with Success criterion 5 partly unverified, stated in the spike and below.

## Issues Encountered

- Build 3 crashed when the user tapped the "Are you up?" notification. Fixed in plan 01-17 and confirmed on build 4.
- Sleep Focus hid the time zone notification, and iOS does not run a suspended app on a zone change, so the notification arrives only when Birdi is next opened. This is a platform limit and is written into the spike.

## Not Verified

- **Success criterion 5, unopened part:** that a weekday alarm rings each morning for 3 or more days without opening Birdi was not run. The user chose to skip it. Only the force quit pass and the 14 day rolling window support it. This is the largest gap.
- **Success criterion 5, ring at the new wall-clock time:** no run was reported in which the new zone's clock had not yet passed the alarm time.
- **Time zone notice:** the banner dismiss and the no-duplicate-on-reopen checks were not reported. A notice while Birdi is closed is not possible on iOS.
- **Reboot:** not tested.
- **Burst per-alarm times, and which tone played** for the WAV, Library/Sounds CAF and AAC variants; whether the 20 s big-endian file loops and the 45 s file runs past 10 s: not captured.
- **Scheduled-alarm limit:** none found up to 200, measured with 0 Birdi alarms scheduled; the limit with real alarms present is unknown.
- **Wake-Up Check:** the notification's own "I'm up" button, and the tap with Birdi closed, backgrounded and open as separate cases, were not reported. Prompt layout at the largest text size, VoiceOver, and the alarm alert over the prompt were not reported.
- **iOS 26:** every result is for iOS 27.2.1.

## Known Stubs

None.

## Threat Flags

None. T-01-33 (mitigated): the lab alarms were cancelled and the time zone was restored by the user; no real alarm was lost. T-01-32 accepted as planned.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Phase 1 plans are all executed (18 of 18). The orchestrator closes the phase.
- Phase 2 tone work can rely on: bundled CAF with extension in `named()`, tones of 25 s or less (a 20 s file looped past 30 s; no cut-off was seen, though the big-endian files were only run for about 10 s).
- The skipped multi-day check is a candidate for the daily-driver trial in Phase 6 or for phase verification.

## Self-Check: PASSED

- `01-SPIKE.md` exists and contains "Spike Checklist", "Success criterion 4", "Success criterion 5" and "Decisions applied".
- Commits `5f358c5`, `5207b10` and `27c050f` are on `gsd/phase-01`.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-19*

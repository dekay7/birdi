---
phase: 02-sunrise-engine-audio
plan: 10
subsystem: bedside-mode
tags: [battery, uidevice, entry-gates, alerts, bedside-mode, notices, userdefaults, xctest, swift-testing]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideSession and coordinator exit funnel (02-01), peek and I'm Up with isEndingByUser (02-04), ring handling (02-05, 02-08), tick loop (02-07), AudioLevel.lowVolumeThreshold and SystemAudioPlayer (02-09)"
provides:
  - "BirdiCore BatteryChargeState, BatteryReading, BatteryGuard, BedsideEntryGate, BedsideEntry.gates, BedsideNotice, BedsideEntryText"
  - "Birdi/Services/BatteryMonitor.swift: BatteryMonitoring, UIDeviceBattery, FakeBattery"
  - "BedsideEnvironment.battery and readOutputVolume; SystemAudioPlayer.currentOutputVolume()"
  - "BedsideCoordinator.requestStart, entryAlert, confirmEntryAlert, cancelEntryAlert, notice, dismissNotice, noticeKey"
  - "BedsideNoticeView banner on Alarms Home; entry alerts on the Next Alarm card"
  - "AlarmScheduler.isResyncing"
affects: [phase-03-heavy-sleeper, phase-02-verification]

requirements-completed: [BED-03, BED-01]

actuals:
  tokens: 12470
  tasks: 3
  commits: 6

commits: 6
plan_head_before: 8e02915eb2858ca951d6e5ba6c768b1fafa8b3ad
plan_head_after: 17765489c000f3e87193acb5060123883887f10a

tech-stack:
  added: []
  patterns:
    - "A fake device seam that reports nothing while monitoring is off, as the real one does, so a read without start() fails a test"
    - "The coordinator decides the entry alerts and their order; the view only shows one and reports the answer"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/BedsideEntry.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/BedsideEntryTests.swift
    - Birdi/Services/BatteryMonitor.swift
    - Birdi/Views/Home/BedsideNoticeView.swift
    - BirdiTests/BedsideEntryFlowTests.swift
  modified:
    - Birdi/Services/BedsideSession.swift
    - Birdi/Services/BedsideCoordinator.swift
    - Birdi/Services/AudioEngine.swift
    - Birdi/Services/AlarmScheduler.swift
    - Birdi/Views/Home/NextAlarmCard.swift
    - Birdi/Views/Home/AlarmsHomeView.swift

key-decisions:
  - "The battery is monitored only during a session, and for the one read before an entry; iOS reports level -1 with monitoring off"
  - "Only an occurrence that had been scheduled can count as removed, so a never scheduled alarm does not end Bedside Mode with a false notice"
  - "The alarm-changed check is skipped while a resync is running, because the stored entries can be half written"
  - "A refused start leaves no Home notice; the alert already said it"

coverage:
  - id: D1
    description: "Below 15 percent unplugged Bedside Mode exits, restores the screen and leaves the paused notice, kept across a relaunch until dismissed or a new start; unknown, charging and full readings never exit"
    requirement: BED-03
    verification:
      - kind: unit
        ref: "BedsideEntryTests.swift and BirdiTests/BedsideEntryFlowTests.swift (CI run 51052270682)"
        status: pass
    human_judgment: false
  - id: D2
    description: "Entry is refused below 15 percent unplugged and warns once when unplugged"
    requirement: BED-03
    verification:
      - kind: unit
        ref: "BedsideEntryGateTests and BedsideEntryFlowTests#testBelowFifteenPercentOffPowerNeverStarts, testOffPowerStartsOnlyAfterTheWarningIsConfirmed (CI run 51052270682)"
        status: pass
    human_judgment: false
  - id: D3
    description: "A volume under 5 percent with a bundled pre-alarm sound warns once before entry; Birdi only reads the volume"
    requirement: BED-01
    verification:
      - kind: unit
        ref: "BedsideEntryGateTests and BedsideEntryFlowTests#testWithBothWarningsEachIsConfirmedInTurn (CI run 51052270682)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Deleting, switching off or moving the Bedside alarm before it rings ends Bedside Mode with the changed notice; I'm Up, the alarm time and a never scheduled alarm do not"
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideEntryFlowTests.swift (20 tests, CI run 51052270682)"
        status: pass
    human_judgment: false
  - id: D5
    description: "On a real phone: the alerts and their order, the Home banner, the real battery and volume readings, and the auto-exit near 15 percent"
    requirement: BED-03
    verification: []
    human_judgment: true
    rationale: "No test renders the alerts or the banner, and UIDeviceBattery and the volume read only run on a device."

duration: 45min
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 10: Bedside Entry Gates and Automatic Exits Summary

**Bedside Mode now refuses to start below 15 percent off power, warns once when unplugged and once on a near-silent volume, ends itself when the battery runs low or its alarm is taken off the schedule, and says why on Alarms Home. All of this is tested on fakes; none of it has run on a phone yet.**

## Performance

- **Duration:** about 45 min (11:28 to 12:13 UTC), mostly macOS CI
- **Tasks:** 3 of 3
- **Files:** 11 (5 created, 6 modified), 967 insertions and 16 deletions
- **Commits:** 6 (`git rev-list --count 8e02915..1776548`)

## Accomplishments

- **Tracer (Task 1):** `BatteryGuard` in BirdiCore, the `BatteryMonitoring` seam, the low battery exit in the Bedside tick, a persisted notice and the Home banner.
- **Entry gates (Task 2):** `BedsideEntry.gates`, `requestStart` with one alert at a time on the Next Alarm card, and a read-only volume function in `AudioEngine.swift`.
- **Alarm changed (Task 3):** the tick ends Bedside Mode when its occurrence leaves the schedule before the alarm time.

## Task Commits

1. **Task 1, RED:** `a7267ed` test(02-10)
2. **Task 1, GREEN:** `5d1e877` feat(02-10)
3. **Task 2, RED:** `499269f` test(02-10)
4. **Task 2, GREEN:** `0567722` feat(02-10)
5. **Task 3, tests:** `d6185d2` test(02-10)
6. **Task 3, GREEN:** `1776548` feat(02-10)

## TDD Gate Compliance

- **BirdiCore RED, Task 1 (valid):** `a7267ed` has the tests and placeholders. `swift-test-core.sh --filter BedsideEntry` exited 1 (5 tests failing); `gsd_run check tdd-red-evidence` returned `RED_EVIDENCE_OK` for `lowMeansUnpluggedAndBelowFifteen()`, which failed on its planned assertion because the placeholder never reports low.
- **BirdiCore RED, Task 2 (valid):** `499269f`; 14 tests run, `RED_EVIDENCE_OK` for `theUnpluggedWarningComesBeforeTheVolumeWarning()`, which got no gates from the placeholder.
- **App tests RED not machine-validated:** app code compiles only on macOS CI. The Task 1 and 2 RED commits name members that did not exist yet, so a run would only have been a compile failure. The Task 3 tests were committed before the implementation but were not run without it.
- No REFACTOR commit.

## Tracer Gate

After `5d1e877` the automated verify passed on that tree: `swift-test-core.sh` 316 tests, `ci-verify.sh ci-macos.yml` success (run 51046667826, 399 app tests). The tracer's `<human-check>` is marked "Not blocking", the plan is `autonomous: true`, `human_verify_mode` is the default `end-of-phase` and there is no `blocking-human` gate, so no checkpoint was raised, as in the earlier plans of this phase. The device check is listed below.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] The entry gates would never see a battery level**
- **Found during:** Task 1 design
- **Issue:** iOS reports an unknown state and level -1 while battery monitoring is off, and it is off before a session starts.
- **Fix:** `requestStart` turns monitoring on for its one read. `FakeBattery` reports unknown while off, so the tests cover it.
- **Commits:** `5d1e877`, `0567722`

**2. [Rule 1 - Bug] A tick loop restarted on an ended session**
- **Issue:** `resume()` ticks and then restarts the loop; that tick can now end the session.
- **Fix:** restart only while the session is active.
- **Commit:** `5d1e877`

**3. [Rule 1 - Bug] A never scheduled alarm would read as changed**
- **Issue:** the plan's check (occurrence not in the schedule) would also end Bedside Mode at once when the alarm was never scheduled, for example before permission is granted.
- **Fix:** only an occurrence seen in the schedule can go missing.
- **Commit:** `1776548`

**4. [Rule 2 - Missing] No check in the middle of a resync**
- **Issue:** a pass saves the entries step by step, so a tick between two steps could see the alarm missing and end Bedside Mode.
- **Fix:** `AlarmScheduler.isResyncing` (a file outside the plan's list); the check waits for the pass to end.
- **Commit:** `1776548`

**5. [Rule 1 - Bug] One of the new tests assumed the wrong thing**
- **Issue:** CI run 51048769565 failed 2 assertions: saving a draft swaps an unknown loop ID for the default.
- **Fix:** the test sets `light_wind` on the saved alarm. No app code changed.
- **Commit:** `0567722`

### Judgment call

**6.** The card keeps its own copy of the alert on screen and waits 0.3 s before opening the next one, and closing an alert never cancels the pending start. SwiftUI does not promise whether it closes the alert before or after it runs the button.

**Total deviations:** 5 auto-fixed, 1 judgment call. **Impact:** one small addition to `AlarmScheduler`.

## Known Limitations

- The device volume is read without activating the audio session, so as not to touch other audio. iOS may report an old value then (02-RESEARCH A7). The device check settles it.
- If the battery falls below 15 percent after the alarm time while the alarm is still ringing, the session ends and Home shows the paused notice the next time, although the alarm already rang.
- The alerts have no UI test. The refusal, the two warnings in a row and the Bedside cover opening after an alert need the device check.

## Known Stubs

None.

## Threat Flags

None beyond the plan's register. T-02-26: warning, refusal and auto-exit are tested. T-02-27: unknown readings and the rounded percent are tested. T-02-28: both automatic exits leave a persisted notice.

## User Setup Required

None.

## On-device checks still to do (end of phase, non-blocking)

1. Unplugged, tap Start Bedside Mode: the warning shows Start Bedside Mode and Don't Start; each does what it says.
2. With the volume all the way down, see Volume is very low; turn it up and confirm no warning. Unplugged with the volume down, both alerts appear one after the other.
3. With Low Power Mode off, leave Bedside Mode running unplugged near 15 percent: it closes by itself and Home shows the paused notice until Dismiss Notice.
4. Below 15 percent unplugged, tap Start Bedside Mode: Battery is low, and Bedside Mode does not open.

## Next Phase Readiness

This was the last plan of Phase 2. Still open from 02-09: a phone call outside the pre-alarm sound's window ends Bedside Mode if it takes Birdi to the background; worth deciding before the phase is closed.

## Self-Check: PASSED

The five created files exist; all 6 commits are ancestors of HEAD; `check_guards.sh` prints `guards OK`; `swift-test-core.sh` passed 325 tests; `check_sounds.py` OK; `ci-verify.sh ci-macos.yml` succeeded on the final code (run 51052270682, 412 app tests). Acceptance greps: paused message 1, `@Test` in BedsideEntryTests 14, `isBatteryMonitoringEnabled` 2, `birdi.bedside.notice` 1, `BedsideNoticeView` in AlarmsHomeView 1, `requestStart` in NextAlarmCard 1, `func requestStart` 1, `currentOutputVolume` 2, `alarmChanged` in BedsideSession 2 and BedsideCoordinator 1, `func test` in BedsideEntryFlowTests 20.

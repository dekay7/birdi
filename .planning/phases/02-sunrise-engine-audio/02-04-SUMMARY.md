---
phase: 02-sunrise-engine-audio
plan: 04
subsystem: bedside-mode
tags: [swiftui, observation, clock-drift, burn-in, peek, im-up, xctest, swift-testing]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideSession, BedsideCoordinator, BedsideView, BedsideEnvironment (screen and sleep seams), BedsideText, NextAlarmCard Bedside button (plan 02-01)"
  - phase: 01-alarm-foundation
    provides: "AlarmLibrary.imUp, isImUpAvailable and imUpWindowStart in BirdiCore, WakeAlarm.spec, scheduler clock"
provides:
  - "BedsideText alarmAt, exitHint, imUpTitle, showImUpActionName"
  - "ClockDrift (BirdiCore): DriftOffset, radius 8, minuteIndex(for:), offset(forMinute:), deterministic and never equal two minutes in a row"
  - "BedsideSession peek(): brightness 0.10 for 5.3 s with a generation counter, one private applyBrightness funnel"
  - "BedsideSession revealImUp(), imUp(), isImUpAvailable, isImUpRevealed, isEndingByUser, controlOpacity, alarm()"
  - "BedsideView tap to peek, minute drift with Reduce Motion crossfade, I'm Up reveal on a dark scrim, Show I'm Up VoiceOver action"
  - "NextAlarmCardModel canStartBedside and bedsideHint; the card disables Start Bedside Mode with the ring-off hint"
affects: [02-05, 02-06, 02-07, 02-08, 02-09, 02-10]

actuals:
  tokens: 11700
  tasks: 3
  commits: 6

plan_head_before: 9df4dc3ad21c5bec053431b311d53f60281d867e
plan_head_after: f8ffe85caa4be186a671ace2316e35a6a9af77aa

tech-stack:
  added: []
  patterns:
    - "Generation counter on every timed UI state (peek, reveal): a wait that finds a newer generation or an exited session ends without touching the screen"
    - "Chain-free 'never the same twice in a row' by splitting the disc into disjoint halves by index parity"
    - "Model fields added with defaulted make parameters so existing call sites and tests compile unchanged"
    - "Test sleeper (PeekGate) that parks each sleep and releases them one by one by index"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/ClockDrift.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ClockDriftTests.swift
  modified:
    - Packages/BirdiCore/Sources/BirdiCore/BedsideText.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/BedsideTextTests.swift
    - Birdi/Services/BedsideSession.swift
    - Birdi/Views/Bedside/BedsideView.swift
    - Birdi/Views/Home/NextAlarmCardModel.swift
    - Birdi/Views/Home/NextAlarmCard.swift
    - BirdiTests/BedsideSessionTests.swift
    - BirdiTests/NextAlarmCardModelTests.swift

key-decisions:
  - "ClockDrift guarantees two minutes in a row never match by construction: even minutes draw from the inner half of the disc's area, odd minutes from the outer half, and the halves share no point. The plan's 'use the next SplitMix64 output when it matches the previous minute' cannot be strict without reading the previous minute's final value, which would make the offset depend on every earlier minute."
  - "Start Bedside Mode is off only when alarm permission is denied (scheduler.authorization != .denied), not when it is merely notDetermined, matching UI-SPEC wording and the schedule banner"
  - "revealImUp changes no brightness: the reveal rides on whatever the screen is at, so the sunrise ramp (plan 02-07) can own brightness in one place"
  - "imUp() is not gated on the button being revealed: the two-step safety is the hidden, non-hit-testable button, and gating on the reveal flag would drop a real tap that lands as the 5 s reveal ends"

patterns-established:
  - "Peek and reveal share BedsideSession.peekSeconds (5.3 = 0.3 fade in + 5 hold) and each has its own generation counter"
  - "BedsideView tap rule: inside the I'm Up window a tap reveals, otherwise it peeks"

requirements-completed: [BED-01, BED-04]

duration: 35min
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 04: Peek, Drift and I'm Up Summary

**The Bedside screen now answers a tap (peek the clock with "Alarm at 6:30 AM" for 5 seconds, or inside the wake window reveal a dim "I'm Up (Turn Off Alarm)" button), moves the clock to a new spot within 8 points every minute, and the Next Alarm card disables Start Bedside Mode with a reason when this device will not ring.**

## Performance

- **Duration:** about 35 min (start time was not recorded at launch; estimated from the first command and commit timestamps). Roughly 20 min of that was waiting on three macOS CI runs, the only compiler for the app target.
- **Tasks:** 3 of 3
- **Files:** 10 changed in code (2 created, 8 modified), 762 insertions and 44 deletions
- **Commits:** 6 (measured from the ledger: `git rev-list --count 9df4dc3..HEAD`)

## Accomplishments

- **Tracer, tap peeks (Task 1):** `BedsideText` gained the four documented strings. `BedsideSession.peek()` raises brightness to 0.10, sets `isPeeking`, waits `environment.sleep(5.3)` and then returns to the target (0 for now). A generation counter plus the active check means a late end never raises brightness over a newer peek or after `exit(_:)` (T-02-11). All session brightness changes go through one private `applyBrightness(_:)`. `BedsideView` made the whole screen tappable, turns the clock `#A31D14` over 0.3 s and hangs "Alarm at ..." and "Swipe up to exit" 48 pt below it (an overlay with an alignment guide, so the clock itself stays centered), fading back over 1 s.
- **Drift (Task 2):** `ClockDrift` in BirdiCore, pure and Foundation only. `BedsideView` offsets the clock and its peek lines together inside the existing minute timeline, 2 s ease-in-out, or a 0.5 s opacity crossfade (new view identity per minute) with Reduce Motion on.
- **I'm Up reveal (Task 3):** inside the Phase 1 window a tap reveals cream lines on a 60 percent black scrim and a 56 pt capsule 64 pt above the bottom safe area (black 45 percent fill, label at `controlOpacity` 0.40). The capsule is invisible and not hit-testable until revealed, so a half-asleep tap cannot reach it (T-02-10). Its tap runs `library.imUp` and, only on success, `exit(.imUp)`, which restores the screen and clears the route through the coordinator. Outside the window the library refuses, nothing changes and the session stays on. "Show I'm Up" is a VoiceOver action offered only while the window is open.
- **Card availability:** `NextAlarmCardModel.canStartBedside` and `bedsideHint` with defaulted `make` parameters; the card disables the button and shows the ring-off line.

```yaml
coverage:
  - id: D1
    description: "alarmAt, exitHint, imUpTitle, showImUpActionName copy"
    requirement: BED-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/BedsideTextTests.swift (5 tests, swift-test-core 255 passed)"
        status: pass
    human_judgment: false
  - id: D2
    description: "Peek: brightness 0.10 for 5.3 s then back, overlapping peeks, no effect after exit, late end never touches restored brightness"
    requirement: BED-01
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideSessionTests.swift (4 peek tests, CI run 50991946159)"
        status: pass
    human_judgment: false
  - id: D3
    description: "ClockDrift: deterministic, within 8 points, never equal to the minute before, all four quadrants, minute index"
    requirement: BED-04
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/ClockDriftTests.swift (5 tests incl. 5000 real minute indexes, swift-test-core 255 passed)"
        status: pass
    human_judgment: false
  - id: D4
    description: "I'm Up reveal and action: window availability, reveal generation, early dismissal stored, exit(.imUp) restores the screen, route cleared, refused outside the window"
    requirement: BED-01
    verification:
      - kind: unit
        ref: "BirdiTests/BedsideSessionTests.swift (7 I'm Up tests, CI run 50991946159, 324 app tests 0 failures)"
        status: pass
    human_judgment: false
  - id: D5
    description: "Start Bedside Mode off with the ring-off hint, off without alarm permission, on by default"
    requirement: BED-01
    verification:
      - kind: unit
        ref: "BirdiTests/NextAlarmCardModelTests.swift (3 new tests, CI run 50991946159)"
        status: pass
    human_judgment: false
  - id: D6
    description: "How the peek, the 2 s drift slide, the Reduce Motion crossfade, the scrim and the I'm Up capsule look and feel on a real OLED in a dark room"
    verification: []
    human_judgment: true
    rationale: "Visual layout (peek lines 48 pt under the clock, scrim size, capsule position, no clipping on the smallest iPhone and iPad) and motion are not asserted by a unit test; planned as the non-blocking end-of-phase device check"
```

## Task Commits

1. **Task 1 (tracer), RED:** `32a2418` test(02-04): failing tests for the peek words and the Bedside peek
2. **Task 1 (tracer), GREEN:** `fabc773` feat(02-04): tap peeks the Bedside clock for 5 seconds
3. **Task 2, RED:** `e91d3f2` test(02-04): failing tests for the minute-by-minute clock drift
4. **Task 2, GREEN:** `09d47c2` feat(02-04): move the Bedside clock to a new spot every minute
5. **Task 3, RED:** `d388522` test(02-04): failing tests for the Bedside I'm Up reveal and the card's Bedside availability
6. **Task 3, GREEN:** `f8ffe85` feat(02-04): I'm Up reveal inside the window and an honest Start Bedside Mode button

## TDD Gate Compliance

- **RED evidence, BirdiCore (valid):** both RED commits hold tests plus placeholder implementations (empty strings, a zero offset), so the targets fail on their assertions instead of at compile time. `bash scripts/swift-test-core.sh --filter BedsideText` exited 1 with `Expectation failed: (BedsideText.exitHint -> "") == "Swipe up to exit"` and `(alarmAt(...) -> "") == "Alarm at 6:30 AM"`. `--filter ClockDrift` exited 1 with `Expectation failed: (offset -> DriftOffset(x: 0.0, y: 0.0)) != (ClockDrift.offset(forMinute: index - 1) -> DriftOffset(x: 0.0, y: 0.0))` and `(seen.count -> 1) == 4`. Semantic assessment: each target ran and failed on the planned assertion for the intended reason (no behavior yet), not on a load or fixture fault.
- **GREEN:** `bash scripts/swift-test-core.sh` passed with 255 tests in 20 suites (250 after Task 1, before the five drift tests).
- **RED for the app tests (BedsideSessionTests peek and I'm Up, NextAlarmCardModelTests): not machine-validated.** App code compiles only on the macOS CI runner, and these RED commits reference members that do not exist yet, so a RED run would end as a compile failure, which asserts nothing. The test commits precede the implementation commits, and every test was green on CI after implementation (runs 50989580191 for Task 1, 50991946159 for Tasks 2 and 3: 324 app tests, 0 failures). Same toolchain limit as plan 02-01, not a skipped step.
- No REFACTOR commit was needed.

## Tracer Gate

After Task 1 (`fabc773`) the automated verify passed (`swift-test-core.sh` 250 tests passed; `ci-verify.sh ci-macos.yml` success, run 50989580191), so the tracer was verified end to end before expansion. The tracer's `<human-check>` is marked "Not blocking" in the plan, `autonomous: true`, no `blocking-human` gate, and `human_verify_mode` is the default `end-of-phase`, so no checkpoint was raised (same as 02-01); the on-device check stays on the end-of-phase list below.

## Deviations from Plan

### Judgment calls (no behavior risk)

**1. [Rule 1 - Bug avoided] ClockDrift never-repeat guarantee built by construction**
- **Found during:** Task 2 design
- **Issue:** the plan says to use the next SplitMix64 output "when the result rounds to the previous minute's offset". Done literally, the previous minute's final value depends on the minute before that, and so on back to 1970, or it compares against the previous raw value and can miss when that minute was itself adjusted. Neither is a guarantee.
- **Fix:** even minutes draw from the inner half of the disc's area (distance below 8/sqrt(2)), odd minutes from the outer half. The halves are disjoint, so two consecutive minutes can never match, for any index, with no look at neighbours. Angle and position still come from SplitMix64 steps seeded with the index, spread evenly over the disc (square root of the area share), clamped a hair inside the radius.
- **Files modified:** Packages/BirdiCore/Sources/BirdiCore/ClockDrift.swift
- **Verification:** tests over indexes 0..<1000 and 5000 present-day indexes assert inequality with the previous minute and `x*x + y*y <= 64`; all four quadrants appear.
- **Commit:** 09d47c2

**2. Alarm permission check:** the plan reads `services.engine.authorization == .authorized`. The card uses `services.scheduler.authorization != .denied`. It is the observable value the schedule banner already reads, matches UI-SPEC ("alarm permission denied"), and does not disable the button in the not-yet-asked state. Commit f8ffe85.

**3. I'm Up VoiceOver action:** implemented with `accessibilityActions { ... }` so "Show I'm Up" is offered only while the window is open (the plan asks for the action "while the window is open"; a plain `accessibilityAction(named:)` cannot be conditional). "Exit Bedside Mode" moved into the same builder, unchanged in name. Commit f8ffe85.

**Total deviations:** 0 auto-fixed bugs, 3 judgment calls. **Impact:** none on scope.

## Issues Encountered

- No local Swift toolchain for app code, so all three CI runs (about 10 minutes each) were the first compile of the app changes. All three passed first time.
- `BedsideSession.revealImUp()` does not touch brightness (the sunrise ramp in plan 02-07 owns it). Until 02-07 lands, inside the window the screen is still at hardware brightness 0, so the revealed scrim and capsule are dim. That is an interim state of the phase, not a defect in this plan.

## Known Stubs

None. `controlOpacity` returns a fixed 0.40 and `targetBrightness` a fixed 0 by plan: plan 02-07 replaces both with ramp values (documented in the code comments), they are not placeholders for missing behavior of this plan.

## Threat Flags

None. No new network, auth or file surface. T-02-10 (half-asleep tap turns the alarm off) is mitigated by the two steps (hidden, non-hit-testable capsule revealed by a tap; label says "(Turn Off Alarm)"; `library.imUp` re-checks the window and returns false outside it, proved by the outside-window test). T-02-11 (late peek end) is mitigated by the generation counter and the active check, proved by the overlapping-peek and after-exit tests.

## User Setup Required

None.

## On-device checks still to do (end of phase, user's choice of build)

1. Tap the Bedside screen before the window: the clock turns red-bright with "Alarm at ..." and "Swipe up to exit" under it for about 5 seconds, then fades back to black over 1 second; screen brightness returns.
2. Leave it on for several minutes: the clock slides a few points each minute (2 seconds). With Reduce Motion on it crossfades instead.
3. Start Bedside Mode on an alarm a few minutes away with sunrise on. Once inside the window a tap shows "I'm Up (Turn Off Alarm)" on a dark scrim; tapping it leaves Bedside Mode and the alarm does not ring.
4. Turn off Ring Alarms on This Device: Start Bedside Mode is disabled and the line under it says why.
5. Check layout on the smallest iPhone and on iPad (clock, peek lines, capsule all visible, nothing clipped).

## Next Phase Readiness

Ready for plan 02-05 and later. Plan 02-07 replaces `targetBrightness` (currently 0) and `controlOpacity` (currently 0.40) with ramp values; `applyBrightness(_:)` is the one place to add the ramp, and `alarm()` and `isEndingByUser` are in place for plan 02-10's alarm-changed check. `BedsideSession.peekSeconds` (5.3) is shared by the peek and the reveal.

## Self-Check: PASSED

Both created files exist (`ClockDrift.swift`, `ClockDriftTests.swift`); all 6 commits (`32a2418`, `fabc773`, `e91d3f2`, `09d47c2`, `d388522`, `f8ffe85`) are ancestors of HEAD; `bash scripts/check_guards.sh` prints `guards OK`; `bash scripts/swift-test-core.sh` passed 255 tests; `bash scripts/ci-verify.sh ci-macos.yml` succeeded on the final tree (run 50991946159, 324 app tests, 0 failures); acceptance greps: `Swipe up to exit` 1, `func peek` 1, `peekBrightness` 2, `func test` in BedsideSessionTests 15 (needs 7), `enum ClockDrift` 1, `@Test` in ClockDriftTests 5 (needs 4), `ClockDrift.offset` 1, `accessibilityReduceMotion` 1, `func imUp` 1, `isEndingByUser` 4 (needs 2), `BedsideText.imUpTitle` 1, `canStartBedside` 2, `func test` in NextAlarmCardModelTests 15 (needs 15).

---
phase: 02-sunrise-engine-audio
plan: 07
subsystem: sunrise-engine
tags: [sunrise, bedside-mode, swiftui, observation, kelvin, ease-in, light-control, xctest, swift-testing]

requires:
  - phase: 02-sunrise-engine-audio
    provides: "BedsideSession, BedsideEnvironment, BedsideView, FakeScreen (02-01); peek, controlOpacity, alarm(), I'm Up reveal (02-04)"
  - phase: 01-alarm-foundation
    provides: "imUpWindowStart, SunriseConfig, WakeAlarm.sunrise and spec, LightControlService and NoOpLightControlService"
provides:
  - "SunriseCurve (BirdiCore): eased cubic ease-in, kelvin(at:), Tanner Helland rgb(kelvin:), washAmplitude, frame(at:), SunriseRGB, SunriseFrame"
  - "WakeWindow (BirdiCore): start from imUpWindowStart, progress(at:), phase(at:), clockOpacity(at:), clockFadeSeconds 30; WakePhase"
  - "LightThrottle (BirdiCore): one update per 12 s while ramping plus one final update at the alarm time"
  - "SunriseEngine (app): update(now:) -> SunriseOutput { screenBrightness, frame, light }; LightCommand"
  - "BedsideSession.tick(), frame, clockOpacity, ramp-driven controlOpacity; one second tick loop; brightness re-applied every tick"
  - "BedsideEnvironment.tickSleep, .light, .hourSleep"
  - "BedsideView flat sunrise wash under the clock, clock fade"
  - "LightControlService.apply(brightness:kelvin:accessoryIDs:) with extension default no-op and explicit NoOpLightControlService.apply"
affects: [02-08-active-alarm, 02-09-audio-engine, 02-10-bedside-exits, phase-05-homekit]

requirements-completed: [SUN-01, SUN-02, SUN-03]

actuals:
  tokens: 13900
  tasks: 3
  commits: 8

plan_head_before: a79dd9c1b06ec6d29722e0f383a5c973e962b350
plan_head_after: a4bd47484f18600d3a83ede9406d2f9e802faad3

tech-stack:
  added: []
  patterns:
    - "Every sunrise value is a pure function of the clock handed in; the engine keeps only the light throttle, so late entry and delayed ticks need no catch-up"
    - "Tick loop holds the session weakly and only for the tick itself, never across the one second wait"
    - "Light updates are fire-and-forget Tasks with errors ignored, so a light backend can never delay the screen or the alarm"
    - "Protocol requirement plus extension default keeps cross-module protocol growth source compatible"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/SunriseCurve.swift
    - Packages/BirdiCore/Sources/BirdiCore/WakeWindow.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/SunriseCurveTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/WakeWindowTests.swift
    - Birdi/Services/SunriseEngine.swift
    - BirdiTests/SunriseEngineTests.swift
  modified:
    - Birdi/Services/BedsideSession.swift
    - Birdi/Views/Bedside/BedsideView.swift
    - Packages/BirdiShared/Sources/BirdiShared/Services/LightControlService.swift
    - Packages/BirdiShared/Tests/BirdiSharedTests/ServiceStubTests.swift
    - BirdiTests/BedsideCoordinatorTests.swift

key-decisions:
  - "The wash color is drawn at washAmplitude = min(1, eased x 6) over black while hardware brightness follows eased, so the color shows before the screen is bright and the first frame is true black (research look tuning, kept as the plan says)"
  - "Light commands depend on sunrise.isEnabled only, never on useScreenSunrise or homeKitConfigured; the no-op service ignores them until Phase 5"
  - "Only the clock digits fade at ramp start; the peek and reveal lines hang in an overlay and stay readable on the wash"
  - "A clock that moves backwards makes LightThrottle send at once rather than stall the lights until the clock catches up"

patterns-established:
  - "BedsideEnvironment grows by defaulted stored properties (tickSleep, light), so every existing call site and test compiles unchanged"
  - "Session tests drive tick() by hand on a TestClock; the loop's own sleeper is an hour so it never fires inside a test"

duration: 56 min
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 07: Sunrise Engine Summary

**In Bedside Mode the screen now warms from black through deep red-orange to soft white along a cubic ease-in, reaching 100 percent and 5500K exactly at the alarm time, with the brightness re-applied every second and one light update per 12 seconds (plus a final one) sent to the injected no-op light service.**

## Performance

- **Duration:** about 56 min (start recorded at launch; roughly 40 min of that was waiting on five macOS CI runs, the only compiler for app code)
- **Tasks:** 3 of 3
- **Files:** 11 changed (6 created, 5 modified), 1093 insertions and 11 deletions
- **Commits:** 8 (measured from the ledger: `git rev-list --count a79dd9c..HEAD`)

## Accomplishments

- **Tracer, the eased wash (Task 1):** `SunriseCurve` and `WakeWindow` in BirdiCore, Foundation only, no clock reads. `eased` is `p*p*p` after clamping (3.7 percent at one third, exactly 1 at 1); `rgb(kelvin:)` reproduces (255,126,0), (255,206,166), (255,237,222) and the research cross-check (255,159,70) at 2500K. `WakeWindow(fireDate:spec:)` starts at `imUpWindowStart`, so sunrise off gets the 30 minute I'm Up window for plan 02-09's audio. `SunriseEngine.update(now:)` gives black and no frame while waiting, the frame while ramping and the full sunrise at and after T0. `BedsideSession` builds the window and engine from the stored alarm in `enter()` and runs a loop that calls `tick()` then waits `tickSleep(1)`. `BedsideView` paints one flat `Color` at `washOpacity` over the black, no gradient, with a one second linear animation joining the ticks.
- **Re-apply, gating, clock fade (Task 2):** `tick()` sets the brightness on every tick even when unchanged (Auto-Brightness cannot hold a wrong value longer than a second). A peek raises the target to at least 0.10 and the ramp wins when it is higher. Sunrise off, or screen sunrise off, leaves the screen black with the clock. `WakeWindow.clockOpacity(at:)` is 1 before the window, 0.5 at 15 s, 0 from 30 s. `controlOpacity` is the frame's 0.40 to 0.90 and 0.40 without a frame.
- **Light updates (Task 3):** `LightControlService.apply(brightness:kelvin:accessoryIDs:)` added to the protocol with an extension default and an explicit no-op in `NoOpLightControlService` (research decision D3). `LightThrottle` sends the first ramping tick, then one per 12 s, plus one final update at the first finished tick. `SunriseEngine` fills `SunriseOutput.light` independent of `useScreenSunrise`; the session sends it in a fire-and-forget Task with errors ignored (T-02-18). No HomeKit row exists in the editor, so SUN-03's "rows hidden" holds as it stood.

```yaml
coverage:
  - id: D1
    description: "Cubic ease-in curve: eased endpoints, clamp, 3.7 percent at one third, strictly increasing; kelvin 1800 to 5500 on the same curve"
    requirement: SUN-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/SunriseCurveTests.swift (9 tests, swift-test-core 289 passed)"
        status: pass
    human_judgment: false
  - id: D2
    description: "Kelvin to RGB at 1800, 2500, 4000, 5500 K within one step, channels clamped; wash amplitude min(1, eased x 6); frame bundling"
    requirement: SUN-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/SunriseCurveTests.swift#rgbAtThreeTemperatures,washAmplitude,frameEnds"
        status: pass
    human_judgment: false
  - id: D3
    description: "Wake window: start from imUpWindowStart (sunrise off gives 30 minutes), progress, phase, DST-safe length, clock fade over 30 s"
    requirement: SUN-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/WakeWindowTests.swift (15 tests)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Session tick drives the fake screen along the eased curve, publishes the frame, holds full brightness at and after T0, stays black before the window, gates on sunrise and screen sunrise, peek rule, clock and control opacity"
    requirement: SUN-01
    verification:
      - kind: unit
        ref: "BirdiTests/SunriseEngineTests.swift (22 tests, CI run 51026863794)"
        status: pass
    human_judgment: false
  - id: D5
    description: "Brightness is set on every tick even when unchanged, so an outside change between ticks is overwritten"
    requirement: SUN-02
    verification:
      - kind: unit
        ref: "BirdiTests/SunriseEngineTests.swift#testEveryTickReappliesTheTargetSoAnOutsideChangeIsOverwritten (CI run 51026863794)"
        status: pass
    human_judgment: false
  - id: D6
    description: "Light updates: throttle (first, every 12 s, one final), 10 or 11 commands over a two minute stretch, accessory IDs passed through, none with sunrise off, still sent with screen sunrise off, a throwing light never touches the screen; apply default and no-op"
    requirement: SUN-03
    verification:
      - kind: unit
        ref: "WakeWindowTests (5 throttle tests), SunriseEngineTests (9 light tests), BirdiSharedTests ServiceStubTests (2 new tests); CI run 51026863794"
        status: pass
    human_judgment: false
  - id: D7
    description: "How the flat wash, the 1800K red-orange start, the clock fade, the low-contrast I'm Up label and the finish at full brightness at the ring look and feel on a real OLED iPhone in a dark room"
    verification: []
    human_judgment: true
    rationale: "Color, perceived brightness, Auto-Brightness behavior on real hardware and the seamless handoff from pure black are not asserted by a unit test; planned as the non-blocking end-of-phase device check"
```

## Task Commits

1. **Task 1 (tracer), RED:** `021a07b` test(02-07) failing tests for the eased curve, wake window and first tick
2. **Task 1 (tracer), GREEN:** `e855d20` feat(02-07) the Bedside screen warms along the eased sunrise
3. **Task 1 fix:** `72292bc` test(02-07) lab alarm test expected brightness 0 at 07:00
4. **Task 2, RED:** `31a72f2` test(02-07) clock fade, re-apply and gating
5. **Task 2, GREEN:** `9fd6646` feat(02-07) fade the clock, ramp-driven control opacity
6. **Task 3, RED:** `fbf6b16` test(02-07) throttled light updates and apply
7. **Task 3, GREEN:** `9f97cdd` feat(02-07) send throttled sunrise steps to the light service
8. **Task 3 fix:** `a4bd474` test(02-07) scoped lock in the recording light

macOS CI (`ci-verify.sh ci-macos.yml`, snapshot mode) succeeded after the tracer fix (run 51018110987), after Task 2 (51024278749) and on the final tree (51026863794).

## TDD Gate Compliance

- **RED evidence, BirdiCore (valid):** each RED commit holds the tests plus placeholder implementations (zeros, a window that starts at the alarm, a throttle that never sends), so the targets fail on their assertions, not at compile time. `bash scripts/swift-test-core.sh --filter "SunriseCurve|WakeWindow"` exited 1 with `Expectation failed: (SunriseCurve.eased(1) -> 0.0) == (1 -> 1.0)` and `(w.start -> 12:00) == (at(6, 40) -> 11:40)`; Task 2 with `(w.clockOpacity(at: at(6, 40, 15)) -> 1.0) == 0.5`; Task 3 with `ThrottleProbe.send(t0)` returning false where true was expected. Semantic assessment: each failed on the planned assertion for the intended reason (behavior missing), not on a load or fixture fault. One first attempt failed to compile (`#expect` cannot call a mutating member); fixed with a probe object before the RED commit.
- **GREEN:** `bash scripts/swift-test-core.sh` passed 280, 284 and 289 tests after the three tasks.
- **RED for the app and BirdiShared tests: not machine-validated.** App and BirdiShared code compile only on the macOS CI runner, and these RED commits reference members that do not exist yet, so a RED run would end as a compile failure, which asserts nothing. The test commits precede the implementation commits and every test was green on CI after implementation. Same toolchain limit as plans 02-01 and 02-04.
- No REFACTOR commit was needed.

## Tracer Gate

After the Task 1 GREEN commit (`e855d20`) the tracer's automated verify was re-run. `swift-test-core.sh` passed but `ci-verify.sh ci-macos.yml` failed (run 51016106082, one test, see Deviation 1). I fixed it under Rule 1 and re-ran before touching Task 2; it then succeeded (run 51018110987), logged `Tracer verified end-to-end` and expansion started. The tracer's `<human-check>` is marked non-blocking, `human_verify_mode` is the default `end-of-phase` and there is no `blocking-human` gate, so no checkpoint was raised; the on-device check stays on the end-of-phase list below.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Outdated brightness expectation in the lab alarm test**
- **Found during:** Task 1 (tracer CI run 51016106082)
- **Issue:** `BedsideCoordinatorTests.testALabAlarmRingingNeverCountsAsARingOrEndsBedsideMode` set the clock to 07:00 and asserted the screen brightness was 0, true only while nothing ramped the screen. With the sunrise on, 07:00 is the finished phase and the screen holds 1.0 (the plan's own rule: hold full sunrise until the Active Alarm or the ring end takes over).
- **Fix:** the assertion now expects 1 with a comment; what the test is about (the lab alarm neither counts as a ring nor ends the session) is unchanged.
- **Files modified:** BirdiTests/BedsideCoordinatorTests.swift
- **Commit:** 72292bc

**2. [Rule 3 - Blocking] NSLock.lock() is unavailable in async methods**
- **Found during:** Task 3 (CI run 51026078182, compile error at `RecordingLight.apply`)
- **Issue:** the plan's recording fake guards its array with a lock; Swift 6 refuses `lock()`/`unlock()` inside an async method.
- **Fix:** `lock.withLock { }` in both the getter and `apply`.
- **Files modified:** BirdiTests/SunriseEngineTests.swift
- **Commit:** a4bd474

### Judgment calls (no behavior risk)

**3. Clock fade applies to the digits only.** The plan says the view sets the clock opacity from `session.clockOpacity`. The peek and reveal lines are an overlay of the clock view, so a fade on the whole clock view would also hide the "Alarm at" lines that the I'm Up reveal shows on the wash. The opacity modifier sits on the digits, before the overlay. Commit 9fd6646.

**4. Extras kept small:** `WakeWindow.init(start:fireDate:)` (needed by tests and the empty-window guard), NaN reads as progress 0 in `SunriseCurve`, `LightThrottle` sends at once when the clock moves backwards, and the wash and clock opacity get a one second linear animation so the screen warms continuously between ticks. `BedsideEnvironment.hourSleep` is a shared static so the default and the fake use one definition.

**5. The loop's first tick** runs when the session's main-actor task first gets control, not synchronously inside `enter()` (as the plan describes: tick, then wait). Tests call `tick()` themselves and the loop's own wait is an hour, so the loop never fires inside a test beyond that first tick, which reads the same clock.

**Total deviations:** 2 auto-fixed (1 bug, 1 blocker), 3 judgment calls. **Impact:** none on scope.

## Issues Encountered

- No local Swift toolchain for app code, so five CI runs (about 10 minutes each) were the compiler; two failed on the two issues above, three passed.
- The interim state noted by plan 02-04 is gone: inside the I'm Up window the screen is now at ramp brightness, so the revealed scrim and capsule are readable.

## Known Stubs

None. `NoOpLightControlService` and the default `apply` do nothing by design until Phase 5's HomeKit service; they are the seam the plan asks for, not a placeholder for missing behavior of this plan.

## Threat Flags

None. No new network, auth or file surface. T-02-17 (tick loop): the loop runs only while `isActive`, `exit(_:)` cancels it and the exit funnel still restores the saved brightness; the finished frame holds at full until the ring handling (plan 02-08) takes over. T-02-18 (light on the alarm path): `apply` runs in a fire-and-forget Task with errors ignored; proved by the throwing-light test.

## User Setup Required

None.

## On-device checks still to do (end of phase, user's choice of build)

1. A 10 minute sunrise alarm, Bedside Mode on: the screen goes from black through deep orange to soft white and is at full brightness right as the alarm rings.
2. The clock fades out over the first 30 seconds of the ramp and the screen becomes one flat color with no horizon.
3. Turn Auto-Brightness on and leave the phone in a dim room: the ramp is not undone (the brightness is set again every second).
4. Tap during the ramp: "Alarm at" lines and the I'm Up capsule are readable on the wash, with the label getting stronger as the alarm nears.
5. The first frames: check there is no visible jump from the pure-black Bedside screen into the ramp on a real OLED (hardware brightness 0.0 is dim, not off, per research).

## Next Phase Readiness

Ready for plan 02-08. `SunriseOutput.frame` and `WakeWindow` are in place for plan 02-09 (`eased(progress)` is the audio fade-in curve and `WakeWindow` the window, including the 30 minute window with sunrise off). Plan 02-08 or the ring-end handling must take over the held full-sunrise screen at T0; plan 02-10's alarm-changed check can read the engine's window from the session. Phase 5 implements `LightControlService.apply` and receives the commands from `BedsideEnvironment.light`.

## Self-Check: PASSED

- All six created files exist (`SunriseCurve.swift`, `WakeWindow.swift`, `SunriseCurveTests.swift`, `WakeWindowTests.swift`, `SunriseEngine.swift`, `SunriseEngineTests.swift`).
- All 8 commits (`021a07b`, `e855d20`, `72292bc`, `31a72f2`, `9fd6646`, `fbf6b16`, `9f97cdd`, `a4bd474`) are ancestors of HEAD.
- `bash scripts/check_guards.sh` prints `guards OK`; `bash scripts/swift-test-core.sh` passed 289 tests; `bash scripts/ci-verify.sh ci-macos.yml` succeeded on the final tree (run 51026863794).
- Acceptance greps: `public enum SunriseCurve` 1, `@Test` in SunriseCurveTests 9 (needs 5), `public struct WakeWindow` 1, `imUpWindowStart` 1, `func tick` 1, `func test` in SunriseEngineTests 22 (needs 12), `clockFadeSeconds` 3, `useScreenSunrise` in SunriseEngine 1, `@Test` in WakeWindowTests 15 (needs 5), `func apply(brightness` in LightControlService 3 (needs 3), ServiceStubTests tests 6 (needs 6), `struct LightThrottle` 1, `environment.light.apply` 1.

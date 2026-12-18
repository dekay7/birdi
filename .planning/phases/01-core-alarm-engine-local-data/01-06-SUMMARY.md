---
phase: 01-core-alarm-engine-local-data
plan: 06
subsystem: infra
tags: [xcodegen, swift, alarmkit, widgetkit, github-actions, macos-ci, birdishared]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "BirdiCore package and SoundCatalog (01-01, 01-04), tone files and sounds.json (01-02), Identity.xcconfig, check_guards.sh, ci-verify.sh and ci-linux.yml (01-05)"
provides:
  - "project.yml: XcodeGen spec for Birdi, BirdiWidgets and BirdiTests plus the local packages (project is generated and gitignored)"
  - "BirdiShared package with BirdiAlarmMetadata (AlarmMetadata under canImport(AlarmKit)) and an exported import of BirdiCore"
  - "Minimal app (BirdiApp), widget bundle and AlarmLiveActivity ActivityConfiguration for AlarmAttributes<BirdiAlarmMetadata>"
  - "ci-macos.yml (job ios): generate, check targets, BirdiCore and BirdiShared tests, app build and tests, zero-test guards, built Info.plist checks"
affects: [01-07, 01-09, 01-10, 01-12, 01-16]

estimate:
  tokens: 55000
actuals:
  tokens: 9500
  tasks: 2
  commits: 2
plan_head_before: d1b088f6ddbb26ab03a51a9e31f681f4f816f9cf
plan_head_after: 6af3ba3a1923edbad055d124755e78f2aa1bc79b

tech-stack:
  added: [xcodegen-2.49.0, actions/upload-artifact-v7.0.2]
  patterns:
    - "Xcode project is generated from project.yml on the runner and never tracked"
    - "Every CI step is separately named so the log shows which check failed"
    - "Zero-test guard reads totalTestCount from xcresulttool so an empty test run fails"
    - "Simulator chosen deterministically (iPhone 17 if available, else first iPhone by name) and exported as SIM_NAME"

key-files:
  created:
    - project.yml
    - Packages/BirdiShared/Package.swift
    - Packages/BirdiShared/Sources/BirdiShared/BirdiShared.swift
    - Packages/BirdiShared/Sources/BirdiShared/Metadata/BirdiAlarmMetadata.swift
    - Packages/BirdiShared/Tests/BirdiSharedTests/BirdiAlarmMetadataTests.swift
    - Birdi/App/BirdiApp.swift
    - BirdiWidgets/BirdiWidgetsBundle.swift
    - BirdiWidgets/AlarmLiveActivity.swift
    - BirdiTests/AppBundleTests.swift
    - .github/workflows/ci-macos.yml
  modified: []

key-decisions:
  - "BirdiTests also depends on the BirdiCore package so the test can import BirdiCore and decode sounds.json with SoundCatalog"
  - "ci-macos.yml triggers on push to every branch, pull_request and workflow_dispatch (option public-every-push from 01-05), with no paths filter"
  - "Simulator step runs before the package tests because the BirdiShared tests need SIM_NAME"

patterns-established:
  - "Built-product plist assertions use plutil -extract on the .app and the embedded .appex found under build/DerivedData"
  - "BirdiShared tests run through xcodebuild from the package directory, because AlarmKit needs an iOS destination"

requirements-completed: [FND-01, FND-03, DATA-06]

coverage:
  - id: D1
    description: "xcodegen generate produces targets Birdi, BirdiWidgets, BirdiTests, scheme Birdi, with BirdiCore and BirdiShared as local packages, and no Xcode project file is tracked"
    requirement: FND-01
    verification:
      - kind: integration
        ref: "ci-macos.yml step 'Check generated targets and scheme' (run 50248345593, output: targets: Birdi, BirdiTests, BirdiWidgets)"
        status: pass
      - kind: other
        ref: "bash scripts/check_guards.sh -> guards OK (guard 7); git ls-files | grep -cE 'xcodeproj|pbxproj' -> 0"
        status: pass
    human_judgment: false
  - id: D2
    description: "macOS CI generates the project, builds all targets for the simulator, runs BirdiTests, BirdiShared and BirdiCore tests, and fails on zero tests"
    requirement: FND-03
    verification:
      - kind: integration
        ref: "bash scripts/ci-verify.sh ci-macos.yml -> success run 50248345593 (all 14 steps green; BirdiShared 4 tests, app 3 XCTests)"
        status: pass
    human_judgment: false
  - id: D3
    description: "BirdiAlarmMetadata is in BirdiShared with the empty, extra-key, unicode and equality behavior, conforms to AlarmMetadata where AlarmKit exists, and is the generic parameter of the widget ActivityConfiguration"
    requirement: DATA-06
    verification:
      - kind: test
        ref: "Packages/BirdiShared/Tests/BirdiSharedTests/BirdiAlarmMetadataTests.swift (4 tests, run on the iOS simulator in CI)"
        status: pass
      - kind: integration
        ref: "widget target compiled against AlarmAttributes<BirdiAlarmMetadata> in CI run 50248345593"
        status: pass
    human_judgment: false
  - id: D4
    description: "Built Birdi.app carries NSAlarmKitUsageDescription, the 4 tone files and sounds.json at the bundle root, and the embedded widget has the widgetkit extension point"
    requirement: FND-01
    verification:
      - kind: test
        ref: "BirdiTests/AppBundleTests.swift (3 tests) and ci-macos.yml step 'Check built Info.plist files', run 50248345593"
        status: pass
    human_judgment: false
  - id: D5
    description: "The alarm actually rings with the bundled tone and the widget renders on a device Lock Screen"
    verification: []
    human_judgment: true
    rationale: "No device or simulator run of AlarmKit was possible here; plan 01-16 covers the device spike. CI proves only that the code compiles and the bundle is laid out correctly."

duration: 25min
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 06: Generated Project, Shared Metadata and macOS CI Summary

**XcodeGen project (app, widget extension, unit tests, BirdiCore and BirdiShared packages) with a shared BirdiAlarmMetadata, plus a macos-26 workflow that builds and tests everything and was green on both runs.**

## Performance

- **Duration:** about 25 min, most of it waiting on two macOS runs (6m55s and 8m34s)
- **Started:** 2026-12-18T07:12:00Z (approximate; start time was not recorded)
- **Completed:** 2026-12-18T07:37:00Z
- **Tasks:** 2
- **Files created:** 10 (no existing file modified)

## Accomplishments

- `project.yml` generates Birdi (application), BirdiWidgets (app-extension, embedded in the app) and BirdiTests (hosted unit tests) with local packages BirdiCore and BirdiShared. Identity values come from `Configs/Identity.xcconfig`; there is no entitlements file and no AlarmKit entitlement key (RESEARCH A11). The generated project, `Birdi/Info.plist` and `BirdiWidgets/Info.plist` stay gitignored.
- `BirdiAlarmMetadata` (label, sunriseTime, hasChallenge) lives in BirdiShared with a tolerant decoder and `AlarmMetadata` conformance inside `#if canImport(AlarmKit)`. The widget's `ActivityConfiguration(for: AlarmAttributes<BirdiAlarmMetadata>.self)` compiled on the first CI run, so the assumed AlarmKit shape from RESEARCH Pattern 2 holds for the widget side.
- `ci-macos.yml` runs 14 named steps: Xcode 26 pin, XcodeGen 2.49.0, generate, sound and guard checks, target and scheme check, simulator choice (iPhone 17 chosen in the log), BirdiCore tests on macOS, BirdiShared tests on the simulator with a zero-test guard, app build and test with a zero-test guard, built Info.plist checks, and an xcresult upload on failure.

## Task Commits

1. **Task 1: Tracer, generated project builds and tests in macOS CI** - `2ff88e2` (feat); CI run 50247042834 green (6m50s)
2. **Task 2: CI covers every target, package and plist check; metadata edge tests** - `6af3ba3` (feat); CI run 50248345593 green (8m34s)

**Plan metadata:** recorded in the docs(01-06) commit that follows this file.

## Files Created/Modified

- `project.yml` - XcodeGen spec for all three targets, two local packages, the Birdi scheme and the Info.plist keys (`NSAlarmKitUsageDescription`, `NSSupportsLiveActivities`, `UIBackgroundModes`, `BGTaskSchedulerPermittedIdentifiers`, `ITSAppUsesNonExemptEncryption`)
- `Packages/BirdiShared/` - Package.swift (tools 6.2, iOS, macOS and watchOS 26), `BirdiShared.swift` (`@_exported import BirdiCore`), `Metadata/BirdiAlarmMetadata.swift`, and 4 Swift Testing tests
- `Birdi/App/BirdiApp.swift` - placeholder root view (plan 01-12 replaces it)
- `BirdiWidgets/BirdiWidgetsBundle.swift`, `BirdiWidgets/AlarmLiveActivity.swift` - minimal Lock Screen and Dynamic Island presentation (plan 01-10 builds the real one)
- `BirdiTests/AppBundleTests.swift` - bundle root files, usage description and every tone in `sounds.json`
- `.github/workflows/ci-macos.yml` - macOS CI; `actions/checkout` pinned to `3d3c42e5...` (v7.0.1) and `actions/upload-artifact` pinned to `cf430e03...` (v7.0.2)

## Decisions Made

- The workflow triggers on every branch push, pull requests and manual dispatch with no paths filter, matching the `public-every-push` option from plan 01-05. Concurrency group `ci-macos-${{ github.ref }}` keeps it separate from ci-linux and from other refs.
- `BirdiTests` depends on the BirdiCore package directly (see deviation 2).

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] A BirdiShared test file was needed in the tracer task**
- **Found during:** Task 1
- **Issue:** The plan creates the `BirdiSharedTests` test target in Task 1 but the test file only in Task 2. A SwiftPM test target with no source directory fails manifest loading, which would break project generation and the whole tracer build.
- **Fix:** Committed a one-test `BirdiAlarmMetadataTests.swift` (the `{}` decode case) in Task 1 and extended it to the full 4 tests in Task 2.
- **Files modified:** `Packages/BirdiShared/Tests/BirdiSharedTests/BirdiAlarmMetadataTests.swift`
- **Committed in:** `2ff88e2`, extended in `6af3ba3`

**2. [Rule 3 - Blocking] BirdiTests needs BirdiCore as a dependency**
- **Found during:** Task 2
- **Issue:** `AppBundleTests` decodes `sounds.json` with `SoundCatalog`, which is in BirdiCore. The test target only depended on the Birdi app target, and relying on transitive package visibility is not guaranteed.
- **Fix:** Added `- package: BirdiCore` to BirdiTests in `project.yml` and imported BirdiCore in the test. CI run 50248345593 confirms it builds and the 3 app tests pass.
- **Files modified:** `project.yml`, `BirdiTests/AppBundleTests.swift`
- **Committed in:** `6af3ba3`

**3. [Minor] Added `mkdir -p ../../build` before the BirdiShared xcodebuild step** so the result bundle path has a parent directory. Also ran the zero-test guard on the BirdiShared result bundle, which the plan listed only for the app.

---

**Total deviations:** 2 auto-fixed (both Rule 3), 1 minor addition
**Impact on plan:** No scope change.

## Authentication Gates

None.

## Issues Encountered

None. Both macOS runs were green on the first attempt; there were no CI fix iterations.

## Not verified

- Nothing here was built or run locally: the machine is Linux with no Swift or Xcode. All Swift compilation and tests ran only in GitHub Actions (Xcode 26.6, simulator iPhone 17).
- AlarmKit behavior at runtime is not exercised. The alarm ringing with a bundled tone (`.named("crisp_chime.caf")`), widget rendering on a real Lock Screen, and `NSSupportsLiveActivities` being sufficient (RESEARCH A12) remain for the device spike in plan 01-16. CI only proves compilation, the bundle layout and the plist keys.
- `swift test` on macOS for BirdiCore logs "Executed 0 tests" for its XCTest section because the package uses Swift Testing; the Swift Testing count was not read from the log. The zero-test guard is applied to the BirdiShared and app result bundles only, not to BirdiCore, which the Linux job also covers.
- The `upload-artifact` step was skipped in both runs (no failure), so it has not been exercised.

## Known Stubs

- `Birdi/App/BirdiApp.swift`: root view is `Text("Birdi")`, intentional; plan 01-12 replaces it.
- `BirdiWidgets/AlarmLiveActivity.swift`: minimal presentation, intentional; plan 01-10 builds the full one.

These do not block this plan's goal (a building, testable project).

## Threat Flags

None. T-01-10 mitigations applied: both actions pinned by full commit SHA, XcodeGen version printed in each run (2.49.0), `permissions: contents: read`, no secrets used. No npm, pip or cargo installs (T-01-SC).

## User Setup Required

None.

## Next Phase Readiness

- Later plans can add sources under `Birdi/`, `BirdiWidgets/` and `Packages/BirdiShared/` and verify with `bash scripts/ci-verify.sh ci-macos.yml`.
- Plan 01-07 (SwiftData models in BirdiShared) can rely on the BirdiShared test job already running on the iOS simulator.
- Local `main` on origin is still at the 01-05 commit; this plan was verified through snapshot branches only and did not push `main`.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

## Self-Check: PASSED

- Files present: `project.yml`, all `Packages/BirdiShared` files, `Birdi/App/BirdiApp.swift`, both `BirdiWidgets` files, `BirdiTests/AppBundleTests.swift`, `.github/workflows/ci-macos.yml`
- Commits `2ff88e2` and `6af3ba3` are ancestors of HEAD; `git rev-list --count` from the recorded base gives 2
- Acceptance criteria re-run: grep counts all at least 1, `bash scripts/check_guards.sh` prints `guards OK`, no tracked xcodeproj paths, `ci-verify: ci-macos.yml success run 50248345593`

---
phase: 01-core-alarm-engine-local-data
plan: 10
subsystem: ui
tags: [widgetkit, activitykit, alarmkit, live-activity, dynamic-island, standby, swiftui, swift-testing]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "BirdiAlarmMetadata and the minimal AlarmLiveActivity ActivityConfiguration (01-06), macOS CI (01-06), check_guards.sh and ci-verify.sh (01-05), swift-test-core.sh (01-01)"
provides:
  - "BirdiCore AlarmDisplay: defaultTitle, title(label:), compactTitle(label:), sunriseLine, challengeLine, lines (Foundation only, tested on Linux)"
  - "AlarmLockScreenView: Lock Screen layout and a large centered StandBy layout driven by isActivityFullscreen"
  - "AlarmIslandViews: expanded leading, center and bottom, compact leading and trailing, and minimal regions"
  - "AlarmLiveActivity wired to both, reading only AlarmAttributes<BirdiAlarmMetadata>"
affects: [01-12, 01-16]

estimate:
  tokens: 35000
actuals:
  tokens: 3600
  tasks: 2
  commits: 3
plan_head_before: dc73d5849ae3404a8d333cf7146ec1d3ec1b46bb
plan_head_after: cfa54765e76c55a893352fa0fed141624f072ae7

tech-stack:
  added: []
  patterns:
    - "Widget display rules live in BirdiCore (AlarmDisplay) so they are tested on Linux; the views only lay out the returned strings"
    - "Nil metadata is treated as BirdiAlarmMetadata() in every view"
    - "Truncation is by Character (prefix on String) and SwiftUI lineLimit(1) with tail truncation, never by UTF-16 or scalar count"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/AlarmDisplay.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDisplayTests.swift
    - BirdiWidgets/Views/AlarmLockScreenView.swift
    - BirdiWidgets/Views/AlarmIslandViews.swift
  modified:
    - BirdiWidgets/AlarmLiveActivity.swift

key-decisions:
  - "Added AlarmDisplay.compactTitle(label:) (prefix(8) over Characters of the trimmed title) in BirdiCore so the emoji-safe compact title is unit tested on Linux instead of only living in a view"
  - "Activity background tint is the alarm's tintColor at 0.18 opacity and the system action foreground is the tintColor itself"
  - "StandBy layout uses @Environment(\\.isActivityFullscreen); it compiled on the runner SDK so the ViewThatFits fallback was not needed"

patterns-established:
  - "Tests that format times fold U+202F and U+00A0 to a plain space so en_US expectations hold on Linux and Apple ICU data"

requirements-completed: [WGT-01, DATA-06]

coverage:
  - id: D1
    description: "AlarmDisplay returns the trimmed title (Alarm when empty), 'Sunrise from <time>' in the calendar time zone and locale, 'Wake-up challenge on', in the fixed order title, sunrise, challenge, with absent lines omitted and no em dash"
    requirement: WGT-01
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDisplayTests.swift (13 tests); bash scripts/swift-test-core.sh -> Test run with 150 tests in 13 suites passed"
        status: pass
    human_judgment: false
  - id: D2
    description: "The widget reads label, sunriseTime and hasChallenge only from context.attributes.metadata (nil treated as default), with no App Group or shared container"
    requirement: DATA-06
    verification:
      - kind: integration
        ref: "ci-macos.yml run 50249976256 and run 50251230899: widget target compiles against AlarmAttributes<BirdiAlarmMetadata> using AlarmLockScreenView and AlarmIslandViews"
        status: pass
      - kind: other
        ref: "grep AlarmDisplay.lines in BirdiWidgets/Views/AlarmLockScreenView.swift -> 1; project.yml has no App Group entitlement"
        status: pass
    human_judgment: false
  - id: D3
    description: "Lock Screen, every Dynamic Island region and a StandBy layout are defined and compile in macOS CI"
    requirement: WGT-01
    verification:
      - kind: integration
        ref: "ci-macos.yml run 50251230899 (all 14 steps success, conclusion success on tree 322f2a4 equal to HEAD cfa5476)"
        status: pass
    human_judgment: false
  - id: D4
    description: "A ringing alarm actually shows its label and sunrise line on the Lock Screen, in the Dynamic Island and in StandBy, and long or emoji labels look right"
    verification: []
    human_judgment: true
    rationale: "Nothing here was rendered. No simulator or device was available; CI proves compilation only. Plan 01-16 covers the device check (plan human-check)."

duration: about 70min wall clock, mostly two macOS CI runs and a gap of about 59 minutes while the second run was waiting
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 10: Lock Screen, Dynamic Island and StandBy Presentation Summary

**BirdiCore `AlarmDisplay` (title, sunrise and challenge lines in a fixed order, Linux tested) feeding a Lock Screen and StandBy view and all Dynamic Island regions in the BirdiWidgets Live Activity, built only from `BirdiAlarmMetadata`.**

## Performance

- **Duration:** about 70 min wall clock (start time not recorded exactly). Real work was short; the rest was two macOS CI runs and waiting.
- **Completed:** 2026-12-18T08:48:30Z
- **Tasks:** 2
- **Files:** 4 created, 1 modified

## Accomplishments

- `AlarmDisplay` in BirdiCore (Foundation only, passes the Foundation-only guard): `title` trims and falls back to "Alarm", `sunriseLine` formats "Sunrise from 6:40 AM" with a `DateFormatter` set from the calendar's time zone and the given locale, `challengeLine` returns "Wake-up challenge on", and `lines` returns title, then sunrise, then challenge with absent lines left out.
- 13 Swift Testing tests cover every `<behavior>` line plus whitespace and newline labels, emoji, CJK and combined-family-emoji labels, the en_GB locale, partial line sets, and the em dash rule. Linux run: 150 tests in 13 suites passed.
- `AlarmLockScreenView` renders the alarm glyph tinted with `context.attributes.tintColor`, the title in `.title2.bold()` with `lineLimit(1)` and tail truncation, and the other lines in secondary `.subheadline`. When `isActivityFullscreen` is true (StandBy) it switches to a large centered layout with `.largeTitle` and `minimumScaleFactor`.
- `AlarmIslandViews` provides expanded leading, center and bottom, compact leading and trailing (first 8 Characters of the title), and minimal. `AlarmLiveActivity` uses all of them (both closures stay, Pitfall 9).
- Two alarms ringing together are two separate activities; the widget holds no shared state and merges nothing.

## Task Commits

1. **Task 1 (tracer, TDD): metadata to tested display text to the Lock Screen view**
   - RED: `3a78796` (test) - tests fail to compile without `AlarmDisplay` (confirmed on Linux)
   - GREEN: `bf2dd26` (feat) - `AlarmDisplay`, `AlarmLockScreenView`, updated `AlarmLiveActivity`
   - Tracer gate: Linux tests pass and `ci-macos.yml` run 50249976256 succeeded before any expansion
2. **Task 2: Dynamic Island regions and StandBy layout** - `cfa5476` (feat); `ci-macos.yml` run 50251230899 succeeded

**Plan metadata:** recorded in the docs(01-10) commit that follows this file.

## Files Created/Modified

- `Packages/BirdiCore/Sources/BirdiCore/AlarmDisplay.swift` - display rules
- `Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDisplayTests.swift` - 13 tests
- `BirdiWidgets/Views/AlarmLockScreenView.swift` - Lock Screen and StandBy layouts
- `BirdiWidgets/Views/AlarmIslandViews.swift` - Dynamic Island region builders
- `BirdiWidgets/AlarmLiveActivity.swift` - ActivityConfiguration wiring, background tint and system action color

## Decisions Made

- Added `compactTitle(label:)` to `AlarmDisplay` (see deviation 1).
- Background tint is the tint color at 0.18 opacity; the plan did not give values.
- `isActivityFullscreen` compiled on the runner SDK (Xcode 26), so the plan's `ViewThatFits` fallback was not used.

## Deviations from Plan

### Auto-fixed Issues

**1. [Minor addition] `AlarmDisplay.compactTitle(label:)` and `compactTitleLength`**
- **Found during:** Task 1
- **Issue:** The plan has the compact trailing region take `prefix(8)` of the title inside the view. That would leave the "emoji stay whole" rule (WGT-01 encoding) with no Linux test.
- **Fix:** Put the `prefix(8)` over Characters in BirdiCore and test it with emoji, family emoji and an empty label. `AlarmIslandViews.compactTrailing` calls it. Behavior is the same as the plan.
- **Files modified:** `AlarmDisplay.swift`, `AlarmDisplayTests.swift`, `AlarmIslandViews.swift`
- **Committed in:** `3a78796`, `bf2dd26`, `cfa5476`

**2. [Minor] The tracer's separate RED commit.** The plan describes one task commit; because the task is `tdd="true"` the tests were committed first (`3a78796`) and the implementation second (`bf2dd26`), so the plan produced 3 commits for 2 tasks.

---

**Total deviations:** 1 minor addition, 1 minor process note. No Rule 1 to 4 deviations.
**Impact on plan:** None on scope or behavior.

## Authentication Gates

None.

## Issues Encountered

- `scripts/ci-verify.sh` exited 1 for Task 2 with "error connecting to api.github.com" while watching run 50251230899, and left its temporary remote branch behind. The run itself had finished `success` (all steps success, checked afterwards with `gh run view`). The pushed snapshot commit `c314fc8` has tree `322f2a43c6ffeb65c160d08b6a51873bbe88f4b4`, identical to the tree of HEAD `cfa5476`, so the green run covers the final code. I deleted the leftover `ci/verify-c314fc817765` remote branch by hand. The plan's acceptance wording ("final line is ci-verify: ... success") was therefore not met literally for Task 2; the equivalent was checked through the GitHub API instead. Task 1's run printed `ci-verify: ci-macos.yml success run 50249976256` normally.

## Not verified

- Nothing was rendered. No Xcode, simulator or device was available here (Linux). CI proves that the widget target compiles and that the app, BirdiShared and BirdiCore tests pass. It does not show how the Lock Screen, Dynamic Island or StandBy actually look, whether `activityBackgroundTint` at 0.18 opacity reads well, whether the StandBy layout is chosen by the system as expected, or how very long or emoji labels lay out on screen. Plan 01-16 holds the on-device check (the plan's human-check).
- `AlarmDisplayTests` ran on Linux (Swift 6.2 image) and in the macOS CI BirdiCore step; the macOS step's per-test count was not read from the log.
- Time formatting with Apple's ICU may differ from Linux in spacing (narrow no-break space before AM or PM); the tests fold those spaces, and the real device output was not inspected.

## Known Stubs

None.

## Threat Flags

None. T-01-21 mitigation applied: labels are rendered with `lineLimit(1)` and tail truncation in every region, and the 60 Character cap comes from `AlarmDraft.validated()` (plan 01-04). No packages installed (T-01-SC). No networking, storage or App Group access added.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Plan 01-12 can set `BirdiAlarmMetadata` (label, sunriseTime, hasChallenge) when scheduling and the widget will present it.
- Plan 01-16 must confirm on a device that a ringing alarm shows the label and sunrise line on the Lock Screen and in the Dynamic Island, and check StandBy and long labels.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

## Self-Check: PASSED

- Files present: `AlarmDisplay.swift`, `AlarmDisplayTests.swift`, `AlarmLockScreenView.swift`, `AlarmIslandViews.swift`, `AlarmLiveActivity.swift`
- Commits `3a78796`, `bf2dd26`, `cfa5476` are ancestors of HEAD; `git rev-list --count dc73d58..HEAD` was 3 before this file
- Acceptance criteria re-run: `AlarmDisplay.lines` 1, `lineLimit(1)` 2, "Sunrise from" in tests 4, `compactTrailing|minimal` in AlarmLiveActivity 4, `AlarmDisplay` in AlarmIslandViews 4, `bash scripts/check_guards.sh` prints `guards OK`, `bash scripts/swift-test-core.sh` passes (150 tests), macOS CI runs 50249976256 and 50251230899 both `success`

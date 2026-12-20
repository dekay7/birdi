---
phase: 02-sunrise-engine-audio
plan: 02
subsystem: settings
tags: [swiftui, settings, acknowledgements, sounds-manifest, copy, swift-testing, xctest]

requires:
  - phase: 01-alarm-foundation
    provides: "SoundCatalog and SoundEntry (sounds.json runtime view), AppServices.catalog and bundledCatalog, SettingsView Form"
provides:
  - "SoundCredits in BirdiCore: sections(from:), licenseName(_:), source(_:), CreditSource, SoundCredit, SoundCreditSection and the fixed copy"
  - "AboutView and AcknowledgementsView (Settings, About, Acknowledgements), generated from the bundled manifest"
  - "BedsideSettingsCopy and BedsideSettingsSection in Settings, between This Device and About"
  - "Alarm Editor notes that state Bedside-only playback (BedsideModeCopy.note and .sunriseNote)"
affects: [02-06, 02-10]

requirements-completed: [SET-02, SET-03, SUN-03]

actuals:
  tokens: 4540
  tasks: 2
  commits: 4

plan_head_before: 71c57594427183af88699c2e9c21a807c31c6e7c
plan_head_after: 0781a881aa782d3a6ec4757bd567ec414c31e0af

tech-stack:
  added: []
  patterns:
    - "Credits are a pure BirdiCore function of the manifest, so the view has no logic to test on a device"
    - "Untrusted manifest text becomes a Link only after a scheme and host check; everything else is plain Text"

key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/SoundCredits.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/SoundCreditsTests.swift
    - Birdi/Views/Settings/AcknowledgementsView.swift
    - Birdi/Views/Settings/BedsideSettingsSection.swift
    - BirdiTests/AcknowledgementsTests.swift
  modified:
    - Birdi/Views/Settings/SettingsView.swift
    - Birdi/Views/Editor/SunriseAudioSections.swift
    - BirdiTests/SettingsFlowTests.swift

key-decisions:
  - "Acknowledgements reads services.catalog each time it opens, so plan 02-06's final sounds are credited with no code change"
  - "An unmapped license id is shown as written rather than relabeled, so nothing is mislabeled (T-02-05)"
  - "Settings section order is This Device, Bedside Mode, About, Diagnostics"
  - "SUN-03 is met by leaving the editor free of HomeKit rows; no disabled placeholders were added"

patterns-established:
  - "App test classes that call AppServices static members are marked @MainActor"

duration: 23min
completed: 2026-12-20
status: complete
---

# Phase 2 Plan 02: Settings Bedside Mode, About and Acknowledgements Summary

**Settings now has a Bedside Mode section (unlocked phone, Guided Access tip, keep it uncovered), an About screen whose Acknowledgements list is built from sounds.json at run time with https-only links, and the Alarm Editor copy says plainly that the pre-alarm sound and screen sunrise play only while Bedside Mode is on.**

## Performance

- **Duration:** about 23 min
- **Tasks:** 2 of 2
- **Files:** 8 changed (5 created, 3 modified), 367 insertions
- **Commits:** 4 (measured from the ledger: `git rev-list --count 71c5759..HEAD`)

## Accomplishments

- **Tracer (Task 1):** `SoundCredits.sections(from:)` lists loops first ("Pre-alarm sounds"), then tones ("Alarm tones"), both in manifest order, never spikes, and omits an empty section. `source(_:)` returns a link only for an `https` URL with a host; `generated:` reads "Generated for Birdi"; `http:`, `javascript:` and anything else are plain text. `licenseName(_:)` maps CC0-1.0, CC-BY-4.0 and CC-BY-3.0 and shows any other id as written. `AboutView` and `AcknowledgementsView` render this, with `ContentUnavailableView` ("No credits to show") when the manifest gives nothing, and the footer under the last section.
- **Bedside section and editor copy (Task 2):** `BedsideSettingsSection` shows the three D-20 paragraphs with `.lineSpacing(4)` and no footer. `BedsideModeCopy.note` and `.sunriseNote` now carry the D-22 wording and the "later update" text is gone.
- **SUN-03:** the editor has no HomeKit rows; the check `cat Birdi/Views/Editor/*.swift | grep -v '^[[:space:]]*//' | grep -ci homekit` prints 0.

```yaml
coverage:
  - id: D1
    description: "Credits built from the manifest: loops then tones, manifest order, no spikes, no empty sections, license names, https-only links, Generated for Birdi, fixed copy"
    requirement: SET-03
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/SoundCreditsTests.swift (6 tests; swift-test-core.sh: 248 tests in 19 suites passed)"
        status: pass
    human_judgment: false
  - id: D2
    description: "The bundled manifest credits crisp_chime, bright_birdsong, soft_bell and rising_tone and no spike_ id"
    requirement: SET-03
    verification:
      - kind: unit
        ref: "BirdiTests/AcknowledgementsTests.swift (2 tests, CI run 50617291840)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Settings, About, Acknowledgements screens and their layout (row spacing, link truncation, empty state, Dynamic Type)"
    requirement: SET-03
    verification:
      - kind: other
        ref: "bash scripts/ci-verify.sh ci-macos.yml (compiles and runs the app target, CI run 50618197607)"
        status: pass
    human_judgment: true
    rationale: "The compiled view is covered; how it looks and reads (row layout, Link styling, empty state, large text) is not asserted by any test"
  - id: D4
    description: "Bedside Mode section with the three paragraphs, placed between This Device and About"
    requirement: SET-02
    verification:
      - kind: unit
        ref: "BirdiTests/SettingsFlowTests.swift#testTheBedsideSettingsParagraphsAreTheThreeDocumentedWords (CI run 50618197607)"
        status: pass
    human_judgment: false
  - id: D5
    description: "The Guided Access menu path in the second paragraph is correct on iOS"
    requirement: SET-02
    verification: []
    human_judgment: true
    rationale: "UI-SPEC assumption A9: the wording 'Settings under Accessibility' was not verified on a device; check before shipping"
  - id: D6
    description: "Alarm Editor notes state Bedside-only playback; no later-update wording; no HomeKit rows"
    requirement: SUN-03
    verification:
      - kind: unit
        ref: "BirdiTests/SettingsFlowTests.swift#testTheEditorSaysPlainlyThatSunriseAndPreAlarmSoundPlayOnlyInBedsideMode (CI run 50618197607)"
        status: pass
      - kind: other
        ref: "grep gates: 0 'arrives in a later update', 2 'plays only while Bedside Mode is on', 0 'homekit' in Birdi/Views/Editor; bash scripts/check_guards.sh prints guards OK"
        status: pass
    human_judgment: false
```

## Task Commits

1. **Task 1 (tracer), RED:** `4008d33` test(02-02): failing SoundCreditsTests, a placeholder SoundCredits and AcknowledgementsTests
2. **Task 1 (tracer), GREEN:** `090c13c` feat(02-02): SoundCredits, AboutView, AcknowledgementsView and the About row
3. **Task 2, RED:** `64d8dc3` test(02-02): the Bedside settings and editor copy tests
4. **Task 2, GREEN:** `0781a88` feat(02-02): Bedside Mode section, Settings order, editor copy

## TDD Gate Compliance

- **RED evidence (BirdiCore, valid):** the RED commit holds `SoundCreditsTests` (6 tests) plus a placeholder `SoundCredits` returning empty values, so the tests fail on assertions rather than at compile time. `bash scripts/swift-test-core.sh --filter SoundCredits` exited 1 with all 6 tests failing, for example `Expectation failed: (SoundCredits.source("generated:scripts/generate_tones.py") → .text("")) == .text("Generated for Birdi")`. `gsd_run check tdd-red-evidence` returned `RED_EVIDENCE_OK` (reason `target_test_failed`, target "only an https source with a host becomes a link"). Semantic assessment: the target executed and failed on the planned assertion for the intended reason (no behavior yet), not on a load or fixture fault.
- **GREEN:** `bash scripts/swift-test-core.sh` passed with 248 tests in 19 suites (242 before).
- **RED for the app tests (AcknowledgementsTests, the two SettingsFlowTests): not machine-validated.** App code compiles only on the macOS CI runner, and the Task 2 RED commit names `BedsideSettingsCopy`, which does not exist yet, so a RED run there would end as a compile failure (`build_failure`), which asserts nothing. The test commits precede the implementation commits and the tests were GREEN on CI after implementation (runs 50617291840 and 50618197607). This is the limit of the toolchain here, as in plan 02-01, not a skipped step.
- No REFACTOR commit was needed.

## Tracer Gate

After Task 1 the automated verify passed (`swift-test-core.sh` 248 tests passed; `ci-verify.sh ci-macos.yml` success, run 50617291840), so the tracer was verified end to end before expansion. The tracer carries no `<human-check>`, `autonomous: true`, no `blocking-human` gate, and `human_verify_mode` is the default `end-of-phase`, so no checkpoint was raised.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Test class not main-actor isolated**
- **Found during:** Task 1 (CI run 50616779689, exit 65)
- **Issue:** `AcknowledgementsTests` called `AppServices.bundledCatalog()`, which is main-actor isolated, from a nonisolated XCTestCase, a compile error under Swift 6.
- **Fix:** marked the class `@MainActor`, as the other app test classes are (the same lesson as plan 02-01).
- **Files modified:** BirdiTests/AcknowledgementsTests.swift
- **Verification:** CI run 50617291840 passed.
- **Commit:** 090c13c

**Total deviations:** 1 auto-fixed (1 bug). **Impact:** none on scope; it cost one CI iteration.

## Issues Encountered

- No local Swift toolchain for app code (CI is the only compiler); one CI iteration failed on the isolation error above, the next passed.
- The RED tests were first written to index `sections[0]`, which would crash the test process against the empty placeholder instead of failing an assertion. Changed to `first?`/`last?` before the RED run so RED is a clean assertion failure.

## Known Stubs

None. The Acknowledgements empty state (`ContentUnavailableView`) is a real fallback for an unreadable manifest, not a stub. Only four tones are in the manifest today; the loops and final sounds arrive with plan 02-06 and are credited automatically.

## Threat Flags

None. No new network, auth or file surface. T-02-04 (only `https` with a host is a link) is covered by `onlyHTTPSBecomesALink` including `http:`, `javascript:`, `https://` and empty; T-02-05 (unmapped license shows as written) by `licenseNames`; T-02-06 by the three Settings paragraphs.

## User Setup Required

None.

## On-device checks still to do (end of phase)

1. Settings: Bedside Mode section reads cleanly between This Device and About, and About, then Acknowledgements opens.
2. Acknowledgements: four tones under "Alarm tones" with "Generated for Birdi", footer visible, nothing tappable for generated sources.
3. Verify the Guided Access wording against a real iPhone (UI-SPEC A9) before shipping.

## Next Phase Readiness

Plan 02-06 only needs to add its loops and tones to `sounds.json`; the credits follow. The Settings Form now has the Bedside Mode, About and Diagnostics order that later plans can add rows to.

## Self-Check: PASSED

All 5 created files exist; all 4 commits are ancestors of HEAD; `bash scripts/check_guards.sh` prints `guards OK`; `bash scripts/swift-test-core.sh` passes 248 tests; `bash scripts/ci-verify.sh ci-macos.yml` succeeded on the final tree (run 50618197607); every task's acceptance greps passed.

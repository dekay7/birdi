---
phase: 03-heavy-sleeper-challenges
plan: 02
subsystem: core
tags: [swift, birdicore, heavy-sleeper, exif, vision]
requires: []
provides:
  - "HeavySleeperConfig.normalized(), countOptions, nearestCount, wordCount, phrase constants"
  - "PhotoObjectCatalog: 16 objects with classifier labels, migration and daily pick"
  - "PhotoRules: EXIF date parsing and the date window"
affects: [alarm-editor, heavy-sleeper-challenges, photo-hunt]
actuals:
  tokens: 7012
  tasks: 3
  commits: 5
commits: 5
plan_head_before: ccc5330000b739d3837ec4a0d8f784c3b6b588f0
plan_head_after: c9dd465739c291e99118f8735193a490804a7e00
tech-stack:
  added: []
  patterns: ["Decoders keep stored values; rules apply in normalized()"]
key-files:
  created:
    - Packages/BirdiCore/Sources/BirdiCore/PhotoObjectCatalog.swift
    - Packages/BirdiCore/Sources/BirdiCore/PhotoRules.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/HeavySleeperConfigTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/PhotoRulesTests.swift
  modified:
    - Packages/BirdiCore/Sources/BirdiCore/Configs.swift
    - Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/ConfigsTests.swift
key-decisions:
  - "03-02: a phrase is trimmed again after the cut at 100 Characters, so normalizing is idempotent"
requirements-completed: [HS-01, HS-06, HS-07]
coverage:
  - id: D1
    description: "Counts and phrase are normalized when an alarm is saved"
    requirement: "HS-01"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/HeavySleeperConfigTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "Object catalog, migration of old names, daily pick and label matching"
    requirement: "HS-06"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/HeavySleeperConfigTests.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "Photo date rule with its four verdicts"
    requirement: "HS-07"
    verification:
      - kind: unit
        ref: "Packages/BirdiCore/Tests/BirdiCoreTests/PhotoRulesTests.swift"
        status: pass
    human_judgment: false
duration: 26min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 02: Config rules, object catalog and photo date Summary

**BirdiCore now has one tested rule each for Heavy Sleeper counts and phrase, the Photo Hunt objects and the age of a chosen photo.**

`requirements-completed` copies the plan's list as the template requires. Later plans still have to build the UI for these requirements.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Counts and phrase | 318b09c | 883cc3f |
| 2 Object catalog | 1980d80 | 5ad40cc |
| 3 Photo date rule | (with GREEN) | c9dd465 |

Task 3 has no separate RED commit: its RED run (51973880431, 6 failures of 355) was made on the working tree with stubs.

## Verification

- ci-linux RED runs: 51972896831 (336 tests), 51973440518 (348, 13 issues), 51973880431 (355). All three passed `check tdd-red-evidence`.
- ci-linux GREEN runs: 51973179514 (336), 51973673038 (348), 51974065346 (355). All passed; 97 script tests in the first.
- ci-macos 51974280989: 443 app tests, 355 BirdiCore tests, 30 BirdiShared tests, 0 failures.
- `scripts/check_guards.sh`: guards OK.

## Deviations from Plan

None in behavior. The one process difference is the missing RED commit for Task 3.

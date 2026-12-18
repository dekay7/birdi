# Phase 1: Core Alarm Engine & Local Data - Pattern Map

**Mapped:** 2026-12-17
**Files analyzed:** ~30 new files (0 modified)
**Analogs found:** 0 code analogs / ~30 (repo is greenfield)

## Greenfield finding

`git ls-files` shows only `.planning/**` (and untracked `docs/`). There is no Swift, Python, YAML or any source code in the repo, so there are no codebase analogs. Nothing was invented. The reference patterns are the RESEARCH.md sections and `docs/BIRDI_BLUEPRINT.md`, listed below. All paths are tracked-source (none are mirrors).

Pattern 1 and the "Code Examples" test block in RESEARCH.md are the only locally verified code (Swift 6.2.4 on Linux). Everything AlarmKit-related is [ASSUMED] until a macOS CI compile.

## File Classification

| New File | Role | Data Flow | Reference (no code analog) | Quality |
|---|---|---|---|---|
| `project.yml` | config | batch | RESEARCH Pattern 6 (l.354-402) | reference |
| `Packages/BirdiCore/Package.swift` | config | n/a | RESEARCH Pitfall 1 (tools-version 6.2), Standard Stack | reference |
| `Packages/BirdiCore/Sources/BirdiCore/*` (AlarmSpec, nextFireDate, occurrences window, skip/undo, imUpWindowStart, wakeUpCheckTimes, resyncPlan, applyEdit) | utility | transform | RESEARCH Pattern 1 (l.230-259), Code Examples (l.564-613) | reference |
| `Packages/BirdiCore/Tests/BirdiCoreTests/*` | test | transform | RESEARCH "Linux test" (l.592-605) | reference, verified |
| Codable config structs (Sunrise/Audio/HeavySleeper, ChallengeType) | model | transform | RESEARCH Pattern 4 (l.346-348), Pitfall 3; blueprint 102-122 | reference |
| `Packages/BirdiShared/Package.swift` | config | n/a | same as BirdiCore, depends on BirdiCore | reference |
| `BirdiShared`: WakeAlarm, WakeRecord, BirdiSchemaV1, BirdiMigrationPlan | model | CRUD | RESEARCH Pattern 3 (l.304-344); blueprint 67-144 | reference |
| `BirdiShared`: AlarmScheduler (@Observable), BirdiAlarmMetadata | service | event-driven | RESEARCH Pattern 2 (l.261-300) | reference, unverified |
| `BirdiShared`: ScheduledOccurrence map in UserDefaults | service | CRUD | RESEARCH diagram l.173-188, Anti-Patterns | reference |
| `Birdi/App`, `Birdi/Views` (Alarms Home, Editor w/ AlarmDraft, Settings) | component | request-response | RESEARCH Pattern 5 (l.350-352) | reference |
| `BirdiWidgets/*` | component | event-driven | RESEARCH Pattern 2 Widget note (l.302) | reference, assumed |
| `Birdi/Resources/Sounds/sounds.json`, `*.caf` | config | file-I/O | RESEARCH Pattern 8 (l.434-439) | reference |
| `scripts/generate_tones.py`, `scripts/check_sounds.py` (+ py tests) | utility | file-I/O | RESEARCH Pattern 8 | reference |
| `scripts/ExportOptions.plist` | config | n/a | RESEARCH l.615-626 | reference |
| `.github/workflows/ci-linux.yml` | config | batch | RESEARCH Pattern 7 Linux job (l.423-432) | reference |
| `.github/workflows/ci-macos.yml` | config | batch | RESEARCH Pattern 7 (l.404-421) | reference |
| `.github/workflows/deploy.yml` | config | batch | RESEARCH Pattern 9 and skeleton (l.441-465, 628-655) | reference |
| `01-SPIKE.md` (FND-07 results) | doc | n/a | RESEARCH l.854 spike checklist | reference |

## Pattern Assignments (by reference source)

### BirdiCore pure functions
Source: RESEARCH l.230-259 and l.564-613.
- Inject `now: Date` and `calendar: Calendar`; never read `Date()` or `TimeZone.current`.
- Core call: `calendar.nextDate(after:matching:matchingPolicy: .nextTime, repeatedTimePolicy: .first)`.
- Step the 14-day window by repeated `nextDate(after: previous)`, never `+86400`.
- `imUpWindowStart` uses `addingTimeInterval` (elapsed offset); sunrise-on uses duration, else 30 min (D-03).
- `wakeUpCheckTimes`: notify at fire+delay, alarm at +30s.
- `resyncPlan` is keyed on `(alarmID, fireDate)`, not the AlarmKit ID.
- Verified DST expectations (America/New_York): spring 2:30 -> 03:00 next day; fall 1:30 fires once at the first (EDT) occurrence; the next search after it goes to the following day.

### BirdiCore tests (Swift Testing)
Source: RESEARCH l.592-605 (`import Testing`, `@testable import BirdiCore`, `@Test`, `#expect`). Run locally with the podman command at l.432. Also add tests for: JSON missing every field, JSON with an extra field, unknown `ChallengeType` falling back to `.shake`.

### SwiftData models
Source: RESEARCH l.304-344 and blueprint l.67-144. Defaults on every property, no `.unique`, `public` classes with `public init`, all `@Model` types in one module, wrapped in `BirdiSchemaV1` with an empty-stage `BirdiMigrationPlan`, and `ModelConfiguration(cloudKitDatabase: .none)`. Do not store the AlarmKit ID map in SwiftData; use per-device UserDefaults.

### AlarmKit scheduling
Source: RESEARCH l.275-300. One `.fixed(Date)` alarm per occurrence; `AlarmPresentation.Alert(title:)` (not the deprecated `stopButton:` form); `AlarmAttributes(presentation:metadata:tintColor:)`; `.named("<file>.caf")` is a hypothesis for the FND-07 spike. Do NOT add an AlarmKit entitlement. `NSAlarmKitUsageDescription` is required in Info.plist (project.yml).

### XcodeGen and CI
Source: RESEARCH l.356-432. Local `packages:` with `path:`, widget embedded via `target:` dependency, widget bundle ID prefixed by the app ID, no committed `.xcodeproj`, `CODE_SIGNING_ALLOWED=NO` for simulator tests, pin Xcode (`/Applications/Xcode_26.6.app`) on `macos-26`. The Linux job must not touch BirdiShared (Pitfall 2).

### Deploy workflow
Source: RESEARCH l.441-465 and l.628-655. Pass secrets via `env:` (not inline `${{ }}` in shell), write the .p8 to `$RUNNER_TEMP` with `chmod 600`, delete it in an `always()` step, trigger on push to `main` plus `workflow_dispatch` only, and keep `concurrency`. Needs a Team key. Bundle ID and Team ID decisions (Step C, C1) come first.

## Shared Patterns
- Time and zone injection: all BirdiCore code (RESEARCH Pattern 1).
- Defaults-everywhere, tolerant Codable: all config structs and `@Model` types (Patterns 3 and 4).
- Em dashes: avoid in user-facing strings (Pitfall 11).
- Sounds: read filenames and limits from `sounds.json`; do not hard-code (Anti-Patterns l.473).

## No Analog Found
All files. Planner should use the RESEARCH.md sections above and `docs/BIRDI_BLUEPRINT.md` (l.24 signing flags, l.67-144 models, l.244-246 licensing).

## Metadata
**Analog search scope:** whole repo (`git ls-files`, `ls`)
**Files scanned:** 15 tracked files, none source code
**Pattern extraction date:** 2026-12-17

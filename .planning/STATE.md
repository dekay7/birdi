---
gsd_state_version: "1.0"
current_phase: 1
current_phase_name: Core Alarm Engine & Local Data
status: planning
stopped_at: Phase 1 context gathered
last_updated: "2026-12-17T23:20:07.881Z"
last_activity: 2026-12-17
last_activity_desc: Roadmap created from ingested docs/BIRDI_BLUEPRINT.md (89 v1 requirements, 6 phases)
state_head: 1c3f08d9a1ef13a6f426bdcbb789622a11301b7e
progress:
  total_phases: 6
  completed_phases: 0
  total_plans: 0
  completed_plans: 0
  percent: 0
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-12-17)

**Core value:** The alarm rings at the right wall-clock time, every time. Sunrise, soundscapes, Watch taps and challenges layer on top of reliable AlarmKit alarms and must never block or delay them.
**Current focus:** Phase 1 - Core Alarm Engine & Local Data

## Current Position

Phase: 1 of 6 (Core Alarm Engine & Local Data)
Plan: 0 of TBD in current phase
Status: Ready to plan
Last activity: 2026-12-17 - Roadmap created from ingested docs/BIRDI_BLUEPRINT.md (89 v1 requirements, 6 phases)

Progress: [░░░░░░░░░░] 0%

## Performance Metrics

**Velocity:**
- Total plans completed: 0
- Average duration: -
- Total execution time: 0.0 hours

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| - | - | - | - |

**Recent Trend:**
- Last 5 plans: -
- Trend: -

*Updated after each plan completion*

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md (locked DEC-01..DEC-05 in the `<decisions>` block, proposed DEC-06..DEC-14 in the Key Decisions table).
Recent decisions affecting current work:

- [DEC-01, locked]: Alarms are rolling 14-day `.fixed(Date)` AlarmKit one-shots; weekly repeat is never used because it cannot skip one occurrence. `resyncAll()` runs on launch, foreground, edit, `.birdi` import, time zone change, day change and a daily `BGAppRefreshTask`.
- [DEC-02, locked]: Heavy Sleeper backup alarms ring about every 60s from T+60s to T+30min, are cancelled on challenge completion, and then stop with `backupChainExhausted`.
- [DEC-03, locked]: Screen sunrise and pre-alarm audio run only while Bedside Mode is open.
- [DEC-04, locked]: Paid Apple Developer Program from day 1; GitHub Actions macOS runners build, test, sign and upload to TestFlight; no local Mac build.
- [DEC-05, locked]: v1 ships 6 pre-alarm loops and 4 alarm tones, CC0 or CC BY only.
- [Ordering]: Linux and simulator work first; signing, TestFlight and the on-device AlarmKit spike last in Phase 1, gated on Apple Developer enrollment.

### Pending Todos

None yet.

### Blockers/Concerns

- **Apple Developer enrollment is still processing (purchased 2026-12-17).** Blocks FND-05 (bundle IDs, App Store Connect app record and API key, signing), FND-06 (TestFlight deploy workflow) and FND-07 (on-device AlarmKit spike), which are sequenced last in Phase 1. It also gates the Phase 4 Watch install through TestFlight and the Phase 5 entitlements (App Groups, iCloud, HomeKit, WeatherKit). Phase 1 cannot close until enrollment is active and those three are done. Source: INGEST-CONFLICTS.md warning, approved by the user.
- Authoring is on Linux with no Xcode. Only BirdiCore can be tested locally with `swift test`. Everything else is verified by GitHub Actions macOS runners, and the Intel MacBook Air (Sonoma 14.8.9) cannot run Xcode 26, so device installs go through TestFlight.
- Phase 1 is the largest phase (32 requirements). Handle it by plan ordering and the enrollment gate, not by splitting.
- Open questions for the Phase 1 device spike: AlarmKit custom tone format, length and location limits, and whether a foreground alarm banner appears.
- Open questions for Phase 3: Mantra (SpeechAnalyzer/SpeechTranscriber) permissions and Photo Hunt label validation with Vision `ClassifyImageRequest`.

## Deferred Items

Items acknowledged and deferred at milestone close, most recent first:

None yet.

## Session Continuity

Last session: 2026-12-17T23:20:07.853Z
Stopped at: Phase 1 context gathered
Resume file: .planning/phases/01-core-alarm-engine-local-data/01-CONTEXT.md

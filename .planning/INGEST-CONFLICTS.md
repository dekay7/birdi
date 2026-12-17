## Conflict Detection Report

### BLOCKERS (0)

(none)

### WARNINGS (1)

[WARNING] Apple Developer enrollment still processing; Phase 1 signing and TestFlight work is gated
  Found: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2, Section 11 Prerequisite) makes an active paid Apple Developer Program account, bundle IDs, an App Store Connect app record and an API key a prerequisite before Phase 1, and Phase 1 includes the TestFlight deploy workflow and a first TestFlight build on the iPhone. The orchestrator reports enrollment is still processing.
  Impact: The TestFlight deploy workflow, signing secrets and the day-1 AlarmKit spike on a real device cannot be completed until enrollment is active. Linux-side BirdiCore work and simulator CI do not depend on it.
  → Acknowledge the dependency; sequence roadmap tasks so enrollment-dependent items (signing, TestFlight, device spike) come after the Prerequisite is marked done.

### INFO (4)

[INFO] Decisions treated as locked per orchestrator instruction
  Note: The source classification has locked: false (SPEC, not an ADR). DEC-01 to DEC-05 in /home/darsh/Documents/birdi/.planning/intel/decisions.md (rolling 14-day one-shots, 30-minute backup chain cap, Bedside-only sunrise and pre-alarm audio, paid program + GitHub Actions to TestFlight, 6 loops + 4 tones CC0/CC BY) are marked locked because the user confirmed them in review and they are recorded in /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md. No contradicting ADR exists in the ingest set.

[INFO] No PRD source; requirements.md is empty by design
  Note: The only document (/home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md) was classified SPEC with medium confidence and has no user stories or acceptance criteria. No requirements were extracted or invented; the roadmapper should derive them from the Phase 1-6 deliverables in intel/context.md and the contracts in intel/constraints.md.

[INFO] Internal cross-reference error in source doc
  Note: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md Section 5 "Scheduling Model" says the DST rules are "in Section 8", but Section 8 is the Sound Library; the DST rules are in Section 9 (Runtime Edge Cases). Captured as CON-07 using the Section 9 content. No functional contradiction.

[INFO] Minor wording drift in source doc
  Note: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md Section 1 says CloudKit sync is "unlocked in the paid phase", while Section 2 says the paid account starts before Phase 1 and CloudKit is enabled in Phase 5. Resolved in favor of Section 2 and Section 11 (CloudKit in Phase 5). Cycle detection found no cross-references (single document, no cycles). Open items (Photo Hunt target labels, Mantra permissions, AlarmKit tone limits) are recorded in intel/context.md, not as conflicts.

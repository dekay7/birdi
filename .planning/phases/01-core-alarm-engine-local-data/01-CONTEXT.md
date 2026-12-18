# Phase 1: Core Alarm Engine & Local Data - Context

**Gathered:** 2026-12-17
**Status:** Ready for planning

<domain>
## Phase Boundary

Phase 1 delivers the reliable alarm core:
- BirdiCore: pure-Swift scheduling logic (occurrences, DST, the 14-day rolling window, skip, Wake-Up Check timing), tested with `swift test` on Linux.
- The XcodeGen `project.yml`, the sound manifest with its license check, and GitHub Actions simulator CI.
- CloudKit-safe, versioned SwiftData models and the `BirdiAlarmMetadata` payload.
- `AlarmScheduler` with `resyncAll()` and a daily `BGAppRefreshTask`.
- Alarms Home with its Next Alarm card, the Alarm Editor, Skip Next, I'm Up and Wake-Up Check.
- BirdiWidgets alarm alerts and the Settings "Ring Alarms on This Device" toggle.

Apple account work: signing, the TestFlight deploy workflow and the on-device AlarmKit spike (FND-05, FND-06, FND-07). Apple Developer enrollment is active as of 2026-12-17, so the A, B, C order is the build order, not a gate. The deploy workflow runs as soon as the Xcode project builds in CI (user decision 2026-12-18), and the device spike runs last.

Requirements: FND-01 to FND-07, DATA-01 to DATA-06, SCHED-01 to SCHED-07, ACT-01 to ACT-03, CHK-01 and CHK-02, HOME-01 to HOME-03, EDIT-01 and EDIT-02, WGT-01, SET-01. These are defined in `.planning/REQUIREMENTS.md`. Sunrise rendering, pre-alarm audio, Bedside Mode, challenges, the briefing, the Watch app and the final sounds belong to later phases.

</domain>

<decisions>
## Implementation Decisions

Project-level locked decisions DEC-01 to DEC-05 and the proposed defaults DEC-06 to DEC-14 in `.planning/PROJECT.md` apply here and are not repeated. The decisions below come from this discussion.

### Skip Next and I'm Up
- **D-01:** Skip Next is undoable. After a skip, the Next Alarm card shows the skipped occurrence ("Skipped Tue 7:00", with an Undo button) until that time passes. Undo clears `skippedOccurrence` and reschedules that one AlarmKit occurrence through `resyncAll()`. After the time passes the skip clears automatically, as ACT-01 requires.
- **D-02:** Saving any change to an alarm in the Alarm Editor clears its pending skip (`skippedOccurrence = nil`) and resyncs. An edit is a fresh start for that alarm. The skip does not carry over to the new time.
- **D-03:** I'm Up opens at T minus the sunrise duration (10, 15, 20 or 30 min) when sunrise is on. When sunrise is off, a fixed 30-minute window before T applies. BirdiCore owns this window calculation and tests it on Linux.
- **D-04:** Skip Next and I'm Up on the Next Alarm card act only on the single soonest upcoming occurrence across all alarms. They never batch-cancel other alarms that morning. Other alarms can be skipped from their own list row, using a swipe action or context menu with the same skip and undo rules. This is a small extension of ACT-01 to list rows.

### New-alarm defaults
- **D-05:** A new alarm starts at 7:00 AM, repeats Monday to Friday, has sunrise on with a 20-minute duration and uses the default alarm tone. These are the editor's initial values. The SwiftData property defaults required by DATA-01 can stay neutral, but the "new alarm" factory must produce these values.
- **D-06:** Phase 1 ships 4 generated placeholder alarm tones. They are script-generated, released as CC0, and stored as `.caf` files under the final IDs `crisp_chime`, `bright_birdsong`, `soft_bell` and `rising_tone`, each with a manifest entry in `sounds.json`. This exercises the tone picker, the manifest and license check, and AlarmKit tone playback now. Phase 2 swaps the audio files without code changes. The generator script is committed so the files are reproducible.
- **D-07:** Wake-Up Check offers delays of 3, 5, 10 and 15 minutes, with 5 selected by default. It is a picker, not a stepper.
- **D-08:** Wake-Up Check is off by default on new alarms, so it is opt-in. Notification permission is requested just-in-time when the user first turns it on, as CHK-01 requires.

### Claude's Discretion
The user chose not to discuss these. The planner decides and records each choice.
- **Bundle ID prefix:** propose a reverse-DNS prefix for Birdi, BirdiWidgets and BirdiWatch. This is a **one-way** choice: IDs are registered with Apple in FND-05 and cannot be renamed. The planner must add a `checkpoint:decision` so the user confirms the exact IDs before registration.
- **Repo and CI triggers:** the repo has no remote yet, and the local branch is `master` while the docs assume `main`. Recommendation: rename the branch to `main` before CI exists, with the user's OK. Run the cheap Linux `swift test` job on every push. Keep the macOS build and test job within budget (for example, push to `main` and PRs) if the repo is private, because private-repo macOS runner minutes are billed at a premium. FND-03 says "every push and pull request", so confirm with the user before narrowing it.
- **Alarms Home layout:** the Next Alarm card content when sunrise is off (for example, hide the sunrise start line), list sort order (by time of day is suggested), row content (time, label, repeat summary, enable toggle), and how to reach Settings (a toolbar button). Use native `List`, `Form` and `Sheet`, dark-mode first, per "Function First, Polish Later".
- **Default pre-alarm loop selection** in the Audio section, while loops are not yet bundled (Phase 2). The default alarm tone is `crisp_chime` unless the planner has a reason to choose otherwise.
- **Toggling an alarm off and on from the list:** whether this also clears a pending skip. Keep it consistent with D-02 if in doubt.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Product and architecture spec
- `docs/BIRDI_BLUEPRINT.md` §2: toolchain, CI and TestFlight signing approach, and the Phase 5 portability rules
- `docs/BIRDI_BLUEPRINT.md` §3: targets and module boundaries (BirdiCore, BirdiShared, Birdi, BirdiWidgets, BirdiWatch)
- `docs/BIRDI_BLUEPRINT.md` §4: data models (`WakeAlarm`, `WakeRecord`, config structs, the UserDefaults ID mapping)
- `docs/BIRDI_BLUEPRINT.md` §5: wake-up timeline, the rolling one-shot scheduling model, and `AlarmScheduler` responsibilities
- `docs/BIRDI_BLUEPRINT.md` §6: just-in-time permissions and fallback copy (no em dashes)
- `docs/BIRDI_BLUEPRINT.md` §8: sound library, manifest fields and license rules
- `docs/BIRDI_BLUEPRINT.md` §9: DST and time zone edge cases. Section 5 wrongly says "Section 8"; the rules are in Section 9.
- `docs/BIRDI_BLUEPRINT.md` §10: screen map for Alarms Home, the Alarm Editor and Settings

### Planning artifacts
- `.planning/PROJECT.md`: locked DEC-01 to DEC-05, proposed DEC-06 to DEC-14, constraints
- `.planning/REQUIREMENTS.md`: Phase 1 requirement IDs and acceptance wording
- `.planning/ROADMAP.md` § Phase 1: success criteria and the A, B, C build-order sequencing
- `.planning/intel/constraints.md`: CON-xx contracts behind each requirement
- `.planning/intel/decisions.md`: full DEC-xx text
- `.planning/INGEST-CONFLICTS.md`: enrollment gate warning (resolved: enrollment active as of 2026-12-17)

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- None. The repository holds only `docs/` and `.planning/`. Phase 1 is greenfield.

### Established Patterns
- No code patterns exist yet. Phase 1 sets them: BirdiCore stays Foundation-only so it builds on Linux, `@Observable` services, and native SwiftUI `Form`, `List` and `Sheet`.

### Integration Points
- `project.yml` (XcodeGen) is the only project definition. Never hand-edit `.pbxproj`.
- GitHub Actions is the only place app targets build. Only BirdiCore can be verified locally, on Linux.

</code_context>

<specifics>
## Specific Ideas

- The Undo affordance for a skip lives on the Next Alarm card and reads like "Skipped Tue 7:00. Undo". Copy is short, plain English and has no em dashes.
- The placeholder tone generator is a committed script, so Phase 2 replaces the outputs rather than inventing a new pipeline.

</specifics>

<deferred>
## Deferred Ideas

None. The discussion stayed within the phase scope.

</deferred>

---

*Phase: 01-core-alarm-engine-local-data*
*Context gathered: 2026-12-17*

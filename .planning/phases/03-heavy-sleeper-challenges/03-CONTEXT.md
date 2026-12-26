# Phase 3: Heavy Sleeper Challenges - Context

**Gathered:** 2026-12-26
**Status:** Ready for planning

<domain>
## Phase Boundary

A Heavy Sleeper alarm cannot be silenced without proving the user is awake, and keeps coming back for up to 30 minutes even after a force-quit or Stop on the Lock Screen. Covers HS-01 to HS-14.

</domain>

<decisions>
## Implementation Decisions

Project decisions DEC-01 to DEC-14 and earlier phase decisions still apply.

### Ringing during a challenge
- **D-01:** Backup rings pause while the user makes progress and resume after about 60 s without it.
- **D-02:** The challenge screen is silent.
- **D-03:** Only real attempts count as progress (shake, tap, speech heard, photo taken). An open screen does not.
- **D-04:** Ringing always ends 30 minutes after the alarm time; quiet time does not extend it.

### Loopholes
- **D-05:** While a challenge is unfinished, the alarm cannot be edited, turned off or deleted (until done or 30 minutes pass).
- **D-06:** I'm Up on a Heavy Sleeper alarm requires the challenge.
- **D-07:** After the 5-second escape hatch, Tap uses the usual tap count (default 50).

### Photo Hunt
- **D-08:** Birdi picks one object at random from the user's list each morning.
- **D-09:** Unlimited retries after an unrecognized photo; the escape hatch is the way out.
- **D-10:** The object list is editable, chosen from objects Birdi can reliably recognize.

### Difficulty
- **D-11:** Shake and tap counts are selectable: 25, 50 (default), 100, 200.
- **D-12:** The optional moving Tap button jumps to a new spot after each tap.
- **D-13:** Mantra matching is forgiving: most words right, small slips allowed.
- **D-14:** The Mantra is said three times.

### Decided after research (2026-12-26)
- **D-15:** Plan the whole phase, but the first plan is a test of the backup chain on the user's phone (locked, untouched). If backups go silent, stop there and ask the user; nothing that depends on the 60 s chain is built before it passes.
- **D-16:** Ringing may resume 1 to 2 minutes after progress stops (refines D-01), because backups are only cancelled one at a time and never rescheduled.
- **D-17:** No new ring starts at or after 30 minutes (refines D-04). If Birdi is closed and the phone is untouched, the last ring (T+29) may run past 30 minutes.
- **D-18:** Backup rings after an unanswered Wake-Up Check end 30 minutes after the original alarm, not after the check.
- **D-19:** In an early I'm Up challenge (before the alarm time) with the Privacy Photo Picker on, accept photos taken after the challenge was opened (refines HS-07, which otherwise requires a date after the alarm time).
- **D-20:** At the 30 minute end, when no other alarm is set, the message is only "Birdi stopped ringing after 30 minutes." Otherwise use the full HS-10 text.

### Notes for the planner
- D-01 refines DEC-02 and HS-09 (backups about every 60 s). Force-quit protection must survive the pause: backups stay scheduled at all times, so a killed or suspended app still rings. Whether AlarmKit allows this reliably needs research; if it does not, ask the user.
- D-02 means opening the challenge also silences the current ring and any pre-alarm sound.

### Claude's Discretion
- Layout of the challenge screen and the editor section, shake threshold, how fuzzy "most words" is, and the reliable object list (validated against Vision labels, HS-06).

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

- `.planning/PROJECT.md`: DEC-02 backup chain
- `.planning/REQUIREMENTS.md`: HS-01 to HS-14
- `.planning/ROADMAP.md`: Phase 3 success criteria
- `.planning/intel/constraints.md`: CON-11 ChallengeEngine, CON-14 permissions, fallback copy
- `docs/BIRDI_BLUEPRINT.md`: sections on data models, ChallengeEngine, permissions, edge cases
- `.planning/phases/02-sunrise-engine-audio/02-CONTEXT.md`: Active Alarm window (D-25), Slide to Wake (D-11)
- `.planning/phases/01-core-alarm-engine-local-data/01-SPIKE.md`: AlarmKit findings

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `HeavySleeperConfig` and `ChallengeType` (BirdiCore `Configs.swift`); `WakeRecord.challengeCompleted` and `backupChainExhausted` already stored.
- `BirdiAlarmMetadata.hasChallenge` already set by the scheduler.
- `ActiveAlarmView` and `ActiveAlarmWindow`: where the challenge goes.
- `AlarmScheduler` and `ScheduledOccurrenceStore`: where the backup chain goes.

### Established Patterns
- Timing logic lives in BirdiCore with Linux tests; app code is tested on CI.

### Integration Points
- AlarmKit alert button ("Open challenge"), Alarm Editor, I'm Up, Wake-Up Check ring.

</code_context>

<specifics>
## Specific Ideas

No specific references.

</specifics>

<deferred>
## Deferred Ideas

None.

</deferred>

---

*Phase: 3-Heavy Sleeper Challenges*
*Context gathered: 2026-12-26*

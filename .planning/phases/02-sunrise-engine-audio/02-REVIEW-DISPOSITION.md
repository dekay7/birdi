---
phase: 02-sunrise-engine-audio
source: 02-REVIEW.md
---

# Phase 2 review disposition

| Finding | Title | Disposition |
|---|---|---|
| CR-01 | Saved brightness is thrown away without being restored when Bedside Mode ends off the foreground | open |
| WR-01 | Backgrounding removes the Active Alarm for a ring that is still sounding, when no Bedside session exists | open |
| WR-02 | Slide to Wake on a different alarm ends the Bedside session for the morning alarm | open |
| WR-03 | The Active Alarm can be shown at brightness 0 | open |
| WR-04 | Bedside Mode runs for alarms that will not ring, and never ends on its own after the alarm time | open |
| WR-05 | Removed sounds have no migration, and scheduled alarms still name the deleted tone files | open |
| WR-06 | VoiceOver probably loses Exit and I'm Up once the clock fades | open |
| WR-07 | The Active Alarm cover cannot present while Home has a sheet open | open |
| IN-01 | The audio controller does not notice a player that stopped silently | open |
| IN-02 | `outputVolume()` on `AudioPlaying` is never called | open |
| IN-03 | A failed stop still closes the Active Alarm | open |
| IN-04 | The sound checker's docstring is stricter than its rule | open |

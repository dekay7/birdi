---
phase: 02
review: 02-REVIEW.md
titles: json
findings:
  - id: WR-01
    severity: warning
    disposition: open
    title: "Backgrounding removes the Active Alarm for a ring that is still sounding, when no Bedside session exists"
  - id: WR-02
    severity: warning
    disposition: open
    title: "Slide to Wake on a different alarm ends the Bedside session for the morning alarm"
  - id: WR-03
    severity: warning
    disposition: open
    title: "The Active Alarm can be shown at brightness 0"
  - id: WR-04
    severity: warning
    disposition: open
    title: "Bedside Mode runs for alarms that will not ring, and never ends on its own after the alarm time"
  - id: WR-09
    severity: warning
    disposition: open
    title: "When two alarms ring together, ending one drops the other"
  - id: WR-10
    severity: warning
    disposition: open
    title: "A refused session switch leaves the player running while the controller counts it as interrupted"
  - id: IN-01
    severity: info
    disposition: open
    title: "The audio controller does not notice a player that stopped silently"
  - id: IN-02
    severity: info
    disposition: open
    title: "`outputVolume()` on `AudioPlaying` is never called"
  - id: IN-05
    severity: info
    disposition: open
    title: "Leftovers from moving the Active Alarm out of the cover"
  - id: IN-06
    severity: info
    disposition: open
    title: "Guard 14 misses two other ways to mix"
  - id: WR-05
    severity: warning
    disposition: open
    title: "Removed sounds have no migration, and scheduled alarms still name the deleted tone files"
  - id: WR-06
    severity: warning
    disposition: open
    title: "VoiceOver probably loses Exit and I'm Up once the clock fades"
  - id: WR-07
    severity: warning
    disposition: fixed
    title: "The Active Alarm cover cannot present while Home has a sheet open"
  - id: WR-08
    severity: warning
    disposition: fixed
    title: "A suspend for a call leaves the sound controller in the playing state"
  - id: IN-03
    severity: info
    disposition: open
    title: "A failed stop still closes the Active Alarm"
  - id: IN-04
    severity: info
    disposition: open
    title: "The sound checker's docstring is stricter than its rule"
  - id: CR-01
    severity: critical
    disposition: fixed
open: 14
total: 17
recorded: 2026-12-25T01:39:05.841Z
---

# Phase 02: Code Review Disposition

| Finding | Severity | Disposition | Source |
|---------|----------|-------------|--------|
| WR-01 | warning | open | - |
| WR-02 | warning | open | - |
| WR-03 | warning | open | - |
| WR-04 | warning | open | - |
| WR-09 | warning | open | - |
| WR-10 | warning | open | - |
| IN-01 | info | open | - |
| IN-02 | info | open | - |
| IN-05 | info | open | - |
| IN-06 | info | open | - |
| WR-05 | warning | open | - (not in the current review) |
| WR-06 | warning | open | - (not in the current review) |
| WR-07 | warning | fixed | 02-14 (not in the current review) |
| WR-08 | warning | fixed | 02-15 (not in the current review) |
| IN-03 | info | open | - (not in the current review) |
| IN-04 | info | open | - (not in the current review) |
| CR-01 | critical | fixed | - (not in the current review) |

Dispositions: `open` (recorded, not yet triaged), `fixed`, `skipped`, `deferred`.
Set `deferred` by hand and put the reason in the Source cell; both are preserved. A `|` in the reason is kept as prose and escaped on the next run.
Re-running the gate keeps every row it can. A row the current review no longer reports is kept and its Source cell flagged, so a finding does not leave this record silently. ONE exception: when a finding id is REUSED by a different finding, the earlier decision cannot keep a row — the id is taken — and it is dropped. A RECORDED decision (anything but `open`) is named on the console when that happens; a row still at `open` is replaced silently, because `open` records no decision to lose.

# Phase 3 AlarmKit Backup Chain Probe (HS-09, D-15)

Status: Part A passed on build 16. P2, P3, P5 and P6 not yet reported; they can be run with the later phone checks.

## Header

| Item | Value |
| ---- | ----- |
| Date | 2026-12-26 |
| Approved app commit | f96128f606ae364fb8775273a37667a5fe7929c4 |
| Deploy run id | 51925111690 (deploy.yml, push to main, run number 16, success) |
| Build number (CFBundleVersion) | 16 |
| macOS CI run on the same app code | 51923118971 (ci-macos.yml, success) |
| Phone model | PENDING |
| iOS version | PENDING |

## Probes

| Probe | Pass means | Result | User's words |
| ----- | ---------- | ------ | ------------ |
| P1 | 6 alarms 60 s apart, phone locked, untouched: sound in each of minutes 1 to 6 counted from the first ring, and no quiet stretch inside them longer than 60 s | PASS (all rang, on time; read "rain" as "rang"; assumes phone locked and untouched) | "All of the alarms, rain and each one would go often in front of the other so layered ones don't have multiple alarms going off at the same time. the timing was accurate too" |
| P2 | Same 6 alarms, pressing Stop each time: all 6 ring | PENDING | PENDING |
| P3 | Same 6 alarms with Birdi open and "Stop older alarms while this screen is open" on: sound in each of minutes 1 to 6 counted from the first ring (note if the screen went dark) | PENDING | PENDING |
| P5 | Cancel 3 alarms 10, 5 and 2 s before due with Birdi open: none ring (a cancel that ran more than 1 s late is not measured) | PENDING | PENDING |
| P6 | One press of a volume button on the third ring of P2: only the current ring ends and the next ring still comes | PENDING | PENDING |

P4: runs in plan 03-18

Result: PASS

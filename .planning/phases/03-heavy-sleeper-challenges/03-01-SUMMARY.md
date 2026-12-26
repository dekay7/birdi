---
phase: 03-heavy-sleeper-challenges
plan: 01
status: complete
---

# 03-01 Summary: AlarmKit chain and cancel probes

## Done
- Added the chain, stop-older and cancel probes to AlarmKit Lab (commit f96128f).
- CI run 51923118971: 443 app tests, 0 failures.
- TestFlight build 16 (deploy.yml run 51925111690).
- Phone test Part A: PASS. See 03-PROBE.md.

## Deviations
- The user's notes give no first-ring time and no minute-by-minute list. PASS rests on "all rang, timing accurate".
- "Phone locked and untouched" is assumed, not stated.
- Parts B to D (P2, P3, P5, P6) not reported; run them with the later phone checks. P5 is unmeasured, so plan 03-09 keeps its planned `BackupChain.lead`.

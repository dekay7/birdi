# Phase 1 AlarmKit Device Spike (FND-07)

Status: opened by plan 01-16 Task 1. Results are filled in by Task 3 from the user's AlarmKit Lab report and notes. Every Result and Evidence cell below is blank until then.

## Header

| Item | Value |
| ---- | ----- |
| Date | 2026-12-18 (build uploaded); measurement date to fill |
| Commit (main and TestFlight build) | 3615638b91a4dfb49a3054d04abed43b73dd2d62 |
| Deploy run id | 50368732608 (deploy.yml, push to main, run number 3, conclusion success) |
| macOS CI run on the same code | 50367858926 (ci-macos.yml, snapshot of the same tree, success) |
| Build number (CFBundleVersion) | 3 (CFBundleShortVersionString 0.1; build 2 was the early app shell from plan 01-08) |
| Device model | to fill from the lab report |
| iOS version | to fill from the lab report |

## Spike Checklist

Evidence column holds the exact lab report line (or the user's note) that supports the Result.

| # | Item | Variant or test | Result | Evidence (report line) |
| - | ---- | --------------- | ------ | ---------------------- |
| 1 | Formats and codecs that ring | spike_be_20s.caf (big-endian CAF) | | |
| 1 | Formats and codecs that ring | spike_le_20s.caf (little-endian CAF) | | |
| 1 | Formats and codecs that ring | spike_pcm_20s.wav (PCM WAV) | | |
| 1 | Formats and codecs that ring | lab_aac.m4a (AAC in Library/Sounds) | | |
| 2 | Maximum duration and looping | spike_be_20s.caf (20 s) | | |
| 2 | Maximum duration and looping | spike_be_45s.caf (45 s, cut-off seconds) | | |
| 3 | File location and named() string | crisp_chime.caf (bundle, with extension) | | |
| 3 | File location and named() string | crisp_chime (bundle, without extension) | | |
| 3 | File location and named() string | lab_libsounds.caf (Library/Sounds) | | |
| 3 | File location and named() string | system default sound | | |
| 4 | Foreground behavior | one variant rung with Birdi open (banner or full-screen alert, alerting seen) | | |
| 5 | Scheduled-alarm limit | Probe alarm limit (limit line from the report) | | |
| 6 | Timing accuracy | Burst of 5 alarms 2, 4, 6, 8, 10 min out, locked (actual ring times) | | |
| 7 | Force quit | test alarm pending, Birdi force quit | | |
| 7 | Reboot | not in the plan's user script; record "not tested" unless the user reports it | | |
| 7 | Time zone change | covered by the Success criterion 5 test below | | |
| 8 | Lock Screen presentation | "Lab: <variant>" and "SC4" label shown by the BirdiWidgets presentation without an App Group | | |

## Success criterion 4

A real alarm rings at the chosen time with the chosen bundled tone while the phone is locked, and the Lock Screen shows the BirdiWidgets presentation with the alarm label.

Test: alarm 3 minutes ahead, label "SC4", tone "Soft Bell", phone locked.

| Check | Result (pass or fail) | Evidence |
| ----- | --------------------- | -------- |
| Rang at the chosen minute | | |
| Played Soft Bell | | |
| Lock Screen showed "SC4" in the BirdiWidgets presentation | | |

## Success criterion 5

After the time zone is changed and Birdi is opened, the Next Alarm card shows the same wall-clock time and the alarm rings at that wall-clock time in the new zone.

Test: alarm 10 minutes ahead, time zone changed by at least 1 hour with Set Automatically off, then restored.

| Check | Result (pass or fail) | Evidence |
| ----- | --------------------- | -------- |
| Next Alarm card shows the same wall-clock time after opening Birdi | | |
| Alarm rang at that wall-clock time in the new zone | | |
| Unopened part (3 or more days, weekday alarm rings without opening Birdi) | pending, human-check after Task 3 | |

## Daily-use checks (Task 2 part D)

| Check | Result | Evidence |
| ----- | ------ | -------- |
| Skip Next then Undo on the card | | |
| I'm Up inside the sunrise window | | |
| Wake-Up Check: tap "I'm up" on the "Are you up?" notification, follow-up alarm stays quiet | | |
| Force quit with a test alarm pending | | |

## Decisions applied

Filled in Task 3. One line per rule (a to e from the plan), each marked applied or "not triggered", with the file changed.

| Rule | Triggered | Change |
| ---- | --------- | ------ |
| (a) big-endian CAF did not ring but little-endian CAF or WAV did: change generator default and regenerate the 4 tones | | |
| (b) playback cut off before 25 s: set default duration to cut-off minus 2 s and regenerate | | |
| (c) probe total below 72: WindowPolicy.standard.maxScheduledAlarms = total minus 8, maxWakeUpChecks = half of that, update ResyncTests.swift | | |
| (d) named() only worked without extension or only from Library/Sounds: change AlarmKitEngine sound name | | |
| (e) no custom variant rang: record "system default sound only", keep default fallback | | |

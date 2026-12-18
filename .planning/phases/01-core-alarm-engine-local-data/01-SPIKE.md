# Phase 1 AlarmKit Device Spike (FND-07)

Status: device session recorded, plan still open. Measured on the user's iPhone with TestFlight build 3. Open items are listed at the end of this file.

Evidence key: "Report" means a line from the AlarmKit Lab report (device model iPhone17,1, report time 13:49:45). "User note" means what the user typed in the chat after the session. Where the user did not say something, the cell says so instead of guessing.

## Header

| Item | Value |
| ---- | ----- |
| Date | 2026-12-18 (build uploaded and device session run) |
| Commit (main and TestFlight build) | 3615638b91a4dfb49a3054d04abed43b73dd2d62 |
| Deploy run id | 50368732608 (deploy.yml, push to main, run number 3, success) |
| macOS CI run on the same code | 50367858926 (ci-macos.yml, snapshot of the same tree, success) |
| Build number (CFBundleVersion) | 3 (CFBundleShortVersionString 0.1) |
| Device model | iPhone17,1 (iPhone), from the report |
| iOS version | 27.2.1, from the report |
| Report time | 13:49:45 |
| Birdi alarms scheduled at report time | 0 (lab alarms still scheduled: 13) |

Note: the device runs iOS 27.2.1. All results below are for iOS 27. They are not measurements for iOS 26.

## Spike Checklist

| # | Item | Variant or test | Result | Evidence |
| - | ---- | --------------- | ------ | -------- |
| 1 | Formats and codecs that ring | spike_be_20s.caf (big-endian CAF) | Rang, custom sound played, Lock Screen showed "Lab: <variant>" | User note: "spike big-endian rang, played the custom sound ... the lock screen does show lab: variant." |
| 1 | Formats and codecs that ring | spike_le_20s.caf (little-endian CAF) | Rang, custom sound played, Lock Screen showed "Lab: <variant>" | User note: "spike little-endian rang, played the custom sound ... the lock screen does show lab: variant." Report: `[13:24:06] Scheduled Spike: little-endian CAF 20 s for 13:25:06 with tone spike_le_20s.caf` (a second one at 13:24:17 for 13:25:17) |
| 1 | Formats and codecs that ring | spike_pcm_20s.wav (PCM WAV) | Rang. The user did not say whether the custom tone or the system default played. | User note: "spike pcm wav rang successfully". Report: `[13:34:05] Spike: PCM WAV 20 s: alerting first seen at 13:34:05, scheduled for 13:34:05, late by 0 s` |
| 1 | Formats and codecs that ring | lab_aac.m4a (AAC in Library/Sounds) | Rang. The user did not say whether the custom tone or the system default played. | User note: "library/sounds aac m4a also rang". Report: `[13:36:24] Scheduled Library/Sounds AAC m4a for 13:37:24 with tone lab_aac.m4a` |
| 2 | Maximum duration and looping | spike_be_20s.caf (20 s file) | Not decided: the user stopped it after about 10 s, before the file's own end, so neither cut-off nor looping was observed for this file. | User note: "i stopped after 10 secconds" |
| 2 | Maximum duration and looping | spike_le_20s.caf (20 s file) | Looped. It was still playing after about 30 s, past the 20 s file length, so playback is not cut off at the file end and does not stop at 30 s. | User note: "i stopped after 30 seconds, it kept looping" |
| 2 | Maximum duration and looping | spike_be_45s.caf (45 s file) | Worked, no cut-off seen in the first 10 s. The user stopped it at about 10 s, so a cut-off beyond 10 s was not tested. | User note: "spike big-endian caf 45s also worked and i stopped it after 10 seconds." Report: `[13:29:08] Scheduled Spike: big-endian CAF 45 s for 13:30:08 with tone spike_be_45s.caf` |
| 3 | File location and named() string | crisp_chime.caf (bundle, with extension) | Works. Custom tone played. | User note: "crisp chime (bundled with extension) worked". Report: `[13:27:12] Scheduled Crisp Chime (bundled, with extension) for 13:28:12 with tone crisp_chime.caf` |
| 3 | File location and named() string | crisp_chime (bundle, without extension) | Rang but with the system default alarm tone. The custom file was not used. `named()` needs the file extension. | User note: "crisp chime without extension played but it played with the system default alarm tone." Report: `[13:30:55] Scheduled Crisp Chime (bundled, no extension) for 13:31:55 with tone crisp_chime` |
| 3 | File location and named() string | lab_libsounds.caf (Library/Sounds, little-endian CAF) | Rang. The user did not say whether the custom tone or the system default played. | User note: "library/sounds little-endian caf rang". Report: `[13:36:00] Library/Sounds little-endian CAF: alerting first seen at 13:36:00, scheduled for 13:36:00, late by 0 s` |
| 3 | File location and named() string | system default sound | Rang fine. | User note: "system default rang just fine". Report: `[13:37:42] Scheduled System default for 13:38:42 with tone system default` |
| 4 | Foreground behavior | crisp_chime.caf rung with Birdi open in the foreground | A small alarm banner appeared (not a full-screen alert). The lab saw the alarm in `alerting` state, one second after its time. | User note: "worked in the foreground and showed a little alarm banner, i stopped after 10 seconds." Report: `[13:28:13] Crisp Chime (bundled, with extension): alerting first seen at 13:28:13, scheduled for 13:28:12, late by 1 s` |
| 5 | Scheduled-alarm limit | Probe alarm limit | Not found. The probe scheduled 200 alarms with no refusal, so the real limit is greater than 200. The probe's own cap of 200 stopped it. Phase 1's `WindowPolicy.standard` (64 alarms) is far below this. | Report: `[13:49:21] No limit reached after 200 probe alarms with 0 Birdi alarms scheduled` and `[13:49:21] Cancelled 200 probe alarms`. Seen on a phone with 0 Birdi alarms, so it does not show how the limit behaves with real alarms present. |
| 6 | Timing accuracy | Burst of 5 alarms at 13:41:02, 13:43:02, 13:45:02, 13:47:02, 13:49:02, locked | All 5 rang. The per-alarm clock times were not captured, and the report holds no lateness for the burst because lateness is only read while the lab screen is open. | User note: "They worked fine it seems". Report: five `Scheduled Burst n of 5` lines, no lateness lines. |
| 6 | Timing accuracy | Lateness measured while the lab screen was open | 1 s, 0 s and 0 s (small samples, screen in front) | Report: Crisp Chime with extension "late by 1 s", PCM WAV "late by 0 s", Library/Sounds little-endian CAF "late by 0 s" |
| 7 | Force quit | Test alarm pending, Birdi force quit | Pass. The alarm still rang. | User note: "force quitting the birdi app still played the alarm" |
| 7 | Reboot | Not in the user script | Not tested | none |
| 7 | Time zone change | Covered by the Success criterion 5 section | See below. Partial. | See below |
| 8 | Lock Screen presentation | "Lab: <variant>" and "SC4" shown by the BirdiWidgets presentation | The label showed on the Lock Screen for the lab variants and for the SC4 alarm. Whether `NSSupportsLiveActivities` or an App Group was needed was not tested separately; it works with the current build configuration. | User notes: "the lock screen does show lab: variant" and "it ... showed SC4" |

## Success criterion 4

A real alarm rings at the chosen time with the chosen bundled tone while the phone is locked, and the Lock Screen shows the BirdiWidgets presentation with the alarm label.

Test: alarm 3 minutes ahead, label "SC4", tone "Soft Bell", phone locked.

Result: **PASS**

| Check | Result | Evidence |
| ----- | ------ | -------- |
| Rang at the chosen minute | pass | User note: "it worked and showed SC4 and rang at that minute" |
| Played Soft Bell | pass | User note: "playing soft bell" |
| Lock Screen showed "SC4" | pass | User note: "showed SC4" |

## Success criterion 5

After the time zone is changed and Birdi is opened, the Next Alarm card shows the same wall-clock time and the alarm rings at that wall-clock time in the new zone.

Test: alarm about 10 minutes ahead, time zone changed by at least 1 hour with Set Automatically off, then restored.

Result: **PARTIAL (not a pass)**

| Check | Result | Evidence |
| ----- | ------ | -------- |
| Next Alarm card shows the same wall-clock time after opening Birdi | pass | User note: "Time still shows the same as I had set" |
| Alarm rang at that wall-clock time in the new zone | **not confirmed** | The user described a new zone that jumped ahead of the alarm time, which moved the one-time alarm to the next day, so it could not ring that day. The user did not report a run where the new zone's clock had not yet passed the alarm time. |
| Alarm returns to the original day when the zone is set back | observed: it does not move back. The user said "This might be fine..." | User note: "if my timezone jumps ahead of the alarm, the alarm moves to the next day, but when putting the timezone back, it doesn't jump back." |
| Unopened part (3 or more days, weekday alarm rings without opening Birdi) | pending, human-check after Task 3 | not yet run |

Open question for the user: did an alarm ring at its wall-clock time in a new zone whose clock had not yet passed that time? And is the "moved to the next day and stays there" behavior for a one-time alarm acceptable, or should the alarm return to the original day when the zone goes back?

## Daily-use checks (Task 2 part D)

| Check | Result | Evidence |
| ----- | ------ | -------- |
| Skip Next then Undo on the card | pass | User note: "Skip next and undo work." |
| I'm Up inside the sunrise window | pass | User note: "I'm up works." |
| Wake-Up Check: tap the "Are you up?" notification | **FAIL: the app crashed** | User note: "when clicking on the notif the app crashed." No crash log has been collected. |
| Wake-Up Check: tap "I'm up" on the notification, follow-up alarm stays quiet | not reported | The user reported only the crash on tapping the notification itself. |
| Force quit with a test alarm pending | pass, the alarm still rang | User note: "force quitting the birdi app still played the alarm" |

Defect: tapping the "Are you up?" notification crashes Birdi. In plan 01-14 this path is `userNotificationCenter(_:didReceive:)` in `Birdi/App/AppDelegate.swift`, which handles both the "I'm up" action and the default tap (`UNNotificationDefaultActionIdentifier`) and then calls `wakeUpChecks.confirm(payload)`. The cause has not been found. No crash log has been collected, and nothing here was run beyond reading the code.

## Decisions applied

| Rule | Triggered | Change |
| ---- | --------- | ------ |
| (a) big-endian CAF did not ring but little-endian CAF or WAV did: change generator default and regenerate the 4 tones | No | None. The big-endian CAF rang with the custom sound, so the `generate_tones.py` default stays. |
| (b) playback cut off before 25 s: set default duration to cut-off minus 2 s and regenerate | No | None. Nothing was cut off. The little-endian file looped past 30 s. Limit of the evidence: the big-endian files were stopped at about 10 s, so a cut-off after 10 s is unobserved for them. The product tones stay at 25 s or less. |
| (c) probe total below 72: lower WindowPolicy.standard caps | No | None. The probe found no limit up to 200, far above 72, so `WindowPolicy.standard` and `ResyncTests.swift` are unchanged. |
| (d) named() only worked without extension or only from Library/Sounds | Finding, no code change | `named()` needs the file extension: without it AlarmKit plays the system default tone. Checked `Birdi/Services/AlarmKitEngine.swift`: it passes `request.toneFileName` straight to `.named(...)`. That value comes from `SoundCatalog.alarmToneFileName(for:)` in `Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift`, which returns the manifest `file` field. All manifest `file` values in `sounds.json` carry an extension (`crisp_chime.caf`, `soft_bell.caf`, and so on), and `check_sounds.py` enforces that. So product tones are already passed with the extension, and nothing can pass an extension-less name. Only the lab's `lab_libsounds.caf` and `lab_aac.m4a` variants use Library/Sounds names, and they carry extensions too. |
| (e) no custom variant rang: record "system default sound only" | Not applicable | Custom bundled CAF tones rang with their own sound. |

## Findings outside the checklist (from the user's notes)

These are product and platform notes, not measurements, and are not applied by this plan.

- New alarm defaults: the user wants recurring days off by default (one-time alarm by default), the days row placed at the bottom of the editor next to the "no days selected means a one-time alarm" text, and a default time of 1 hour after the current time. These belong to the editor UX and are not changed here.
- The measurements are from iOS 27.2.1. The user asked whether the project should target the latest Xcode and Swift for iOS 27 rather than iOS 26. This is a project-level question and nothing here changes it.

## Still blank or open

- Burst timing: per-alarm clock times and lateness for the 5 alarms (all 5 rang).
- Whether the PCM WAV, Library/Sounds little-endian CAF and Library/Sounds AAC played the custom tone or the system default tone (each only "rang").
- Whether the 20 s big-endian CAF loops, and whether the 45 s file is cut off after 10 s (the user stopped both at about 10 s).
- The probe found no limit up to 200, and was run with 0 Birdi alarms scheduled.
- Reboot behavior: not tested.
- Success criterion 5: ring at wall-clock time in the new zone not confirmed (open question above); the unopened-app multi-day check is pending.
- Wake-Up Check notification tap crashed the app: defect open in plan 01-14, no crash log yet.
- Whether "I'm up" on the notification keeps the follow-up alarm quiet was not reported.

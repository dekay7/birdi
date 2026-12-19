# Phase 1 AlarmKit Device Spike (FND-07)

Status: finished on 2026-12-19. The AlarmKit measurements come from TestFlight build 3. The Wake-Up Check, "Are you up?" prompt and time zone results come from the follow-up builds 4, 5 and 6 on the same iPhone (iPhone17,1, iOS 27.2.1). Items that were not run or not reported are listed under "Still blank or open" at the end, with the reason.

Evidence key: "Report" means a line from the AlarmKit Lab report (device model iPhone17,1, report time 13:49:45). "User note" means what the user typed in the chat after the session. Where the user did not say something, the cell says so instead of guessing.

Builds on this device:

| Build | What it carried |
| ----- | --------------- |
| 3 | The spike build (commit 3615638). All AlarmKit measurements below. Wake-Up Check notification tap crashed. |
| 4 | Plan 01-17: the notification tap crash fix (completion-handler delegate form) and the time zone change notice. |
| 5 | The follow-up alarm offset changed to 60 seconds, and the full-screen "Are you up?" prompt (plan 01-18). |
| 6 | Commit 8de9554: the prompt window starts when the alarm rings and ends when the follow-up rings. |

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
| 7 | Time zone change | Covered by the Success criterion 5 section | See below. Partial: the card and the notice were checked; ringing at the wall-clock time in a new zone was not confirmed. | See below |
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
| Time zone notice, in-app banner (plan 01-17, builds 4 to 6) | pass | The banner appeared. The banner dismiss and the no-duplicate-on-reopen checks were not reported. |
| Time zone notice, local notification (builds 4 to 6) | pass, with a platform limit | The notification arrived only when Birdi was opened after the zone changed. iOS does not run a suspended app on a zone change, so a notification cannot arrive while Birdi is closed. While Sleep Focus was on, the notification did not show and was not found in Notification Center; with Focus off it arrived on opening Birdi. Notifications for Birdi were allowed with banners. User note: "I only got the notification after I opened the Birdi app after changing the time zone." Nothing in Birdi removes the notification. When Birdi stays open the banner disappears after a few seconds, which is iOS's normal foreground banner. User note: "the notification goes away if the birdi app continues to stay open". |
| Unopened part (3 or more days, weekday alarm rings without opening Birdi) | **not run, skipped by the user's choice** | The user chose to skip the multi-day check. This part of Success criterion 5 stays unverified. |

Open questions that remain: no run was reported in which the new zone's clock had not yet passed the alarm time, so ringing at the wall-clock time in the new zone is still not confirmed. The "moved to the next day and stays there" behavior of a one-time alarm was met by the notice from plan 01-17 (it names each alarm that moved to another day); the user did not ask for the alarm to return to the original day, and no code changed for it.

Overall result for Success criterion 5: the Next Alarm card and the time zone notice are confirmed on the device. The ring at the new wall-clock time and the multi-day unopened-app check are not confirmed.

## Daily-use checks (Task 2 part D)

| Check | Result | Evidence |
| ----- | ------ | -------- |
| Skip Next then Undo on the card | pass | User note: "Skip next and undo work." |
| I'm Up inside the sunrise window | pass | User note: "I'm up works." |
| Wake-Up Check: tap the "Are you up?" notification, build 3 | **FAIL: the app crashed** | User note: "when clicking on the notif the app crashed." No crash log was collected. The crash was UIKit's snapshot assertion off the main thread (see below). |
| Wake-Up Check: tap the "Are you up?" notification, build 4 | pass | The tap no longer crashes; the user said it works now. The user did not report closed, backgrounded and open as separate cases. |
| Wake-Up Check: tap "I'm up" on the notification, follow-up alarm stays quiet | not reported | The user reported only the crash on tapping the notification itself. (The in-app "I'm up" below did cancel the follow-up.) |
| Force quit with a test alarm pending | pass, the alarm still rang | User note: "force quitting the birdi app still played the alarm" |

Defect found on build 3 and fixed: tapping the "Are you up?" notification crashed Birdi. The cause was the async form of `userNotificationCenter(_:didReceive:)` in `Birdi/App/AppDelegate.swift`: the compiler-made bridge called UIKit's completion handler off the main thread and UIKit asserted. Plan 01-17 switched both delegate methods to the completion-handler form (a main-actor Task calls the completion once on every path) and added guard 8 in `scripts/check_guards.sh`. Build 4 confirmed on the device that the tap no longer crashes.

### Follow-up alarm offset

The user chose 60 seconds instead of 30 seconds between the "Are you up?" notification and the follow-up alarm (commits deef606 and bf74800, the test update). The delay picker (3, 5, 10, 15 minutes) is unchanged.

### "Are you up?" prompt (plans 01-17 and 01-18, builds 5 and 6)

| Check | Build | Result | Evidence |
| ----- | ----- | ------ | -------- |
| "I'm up" on the prompt | 5 | pass | User note: "I'm up worked." |
| Tapping the notification removes it from Notification Center | 5 | observed, normal iOS behavior | At that time the prompt did not reappear on later opens once its 60 second window had passed. This showed the window was too narrow. |
| "Not yet" | 5 | works as designed | It left the follow-up ringing. The prompt did not return until Birdi had been in the background or the notification was tapped again, as designed. |
| Window change | 6 | user decision 2026-12-19 | The window now starts when the alarm rings and ends when the follow-up rings. Reason: people on Do Not Disturb may not see the notification, and the prompt gives them a way to cancel the follow-up. Commit 8de9554. |
| 1. Opening Birdi before the notification is due shows the prompt, and "I'm up" cancels the follow-up | 6 | pass | User note: "Worked." |
| 2. The prompt still shows after the notification was tapped away or cleared | 6 | pass | User note: "Worked" |
| 3. After the follow-up has rung the prompt no longer appears | 6 | pass | User note: "True, the prompt no longer appears." |
| 4. With a Focus on (notification hidden), the prompt still appears on opening Birdi | 6 | pass | User note: "Worked." |

Not tested: the full-screen layout at the largest text size, VoiceOver, whether the alarm's own alert shows above the prompt when the follow-up rings while the prompt is open, and a cold launch from a tap shown separately. None was reported.

## Decisions applied

| Rule | Triggered | Change |
| ---- | --------- | ------ |
| (a) big-endian CAF did not ring but little-endian CAF or WAV did: change generator default and regenerate the 4 tones | No | None. The big-endian CAF rang with the custom sound, so the `generate_tones.py` default stays. |
| (b) playback cut off before 25 s: set default duration to cut-off minus 2 s and regenerate | No | None. Nothing was cut off. The little-endian file looped past 30 s. Limit of the evidence: the big-endian files were stopped at about 10 s, so a cut-off after 10 s is unobserved for them. The product tones stay at 25 s or less. |
| (c) probe total below 72: lower WindowPolicy.standard caps | No | None. The probe found no limit up to 200, far above 72, so `WindowPolicy.standard` and `ResyncTests.swift` are unchanged. |
| (d) named() only worked without extension or only from Library/Sounds | Finding, no code change | `named()` needs the file extension: without it AlarmKit plays the system default tone. Checked `Birdi/Services/AlarmKitEngine.swift`: it passes `request.toneFileName` straight to `.named(...)`. That value comes from `SoundCatalog.alarmToneFileName(for:)` in `Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift`, which returns the manifest `file` field. All manifest `file` values in `sounds.json` carry an extension (`crisp_chime.caf`, `soft_bell.caf`, and so on), and `check_sounds.py` enforces that. So product tones are already passed with the extension, and nothing can pass an extension-less name. Only the lab's `lab_libsounds.caf` and `lab_aac.m4a` variants use Library/Sounds names, and they carry extensions too. |
| (e) no custom variant rang: record "system default sound only" | Not applicable | Custom bundled CAF tones rang with their own sound. |

No spike decision rule (a) to (e) triggered a change to `scripts/generate_tones.py`, the four product tone files, `WindowPolicy.standard`, `ResyncTests.swift` or `AlarmKitEngine.swift`. The only code changes after the spike came from the device session's defects and decisions, not from the rules: plan 01-17 (notification tap crash fix and time zone notice), plan 01-18 (the "Are you up?" prompt), the 60 second follow-up offset, and the prompt window change in commit 8de9554. This plan's own commits changed no app code.

## Findings outside the checklist (from the user's notes)

These are product and platform notes, not measurements, and are not applied by this plan.

- New alarm defaults: the user wants recurring days off by default (one-time alarm by default), the days row placed at the bottom of the editor next to the "no days selected means a one-time alarm" text, and a default time of 1 hour after the current time. These belong to the editor UX and are not changed here.
- The measurements are from iOS 27.2.1. The user asked whether the project should target the latest Xcode and Swift for iOS 27 rather than iOS 26. This is a project-level question and nothing here changes it.

## Still blank or open

Not verified, and why:

- **Success criterion 5, unopened part (3 or more days, a weekday alarm rings each morning without opening Birdi): not run.** The user chose to skip it. The scheduler's rolling window (`WindowPolicy.standard`, 14 days) and the force quit pass above are the only evidence that alarms ring without Birdi open. This part of the criterion stays partly unverified.
- **Success criterion 5, ring at the new wall-clock time: not confirmed.** No run was reported in which the new zone's clock had not yet passed the alarm time.
- **Time zone notice banner dismiss and no-duplicate-on-reopen: not reported.**
- **Time zone notice while Birdi is closed: not possible on iOS.** A suspended app is not run on a zone change, so the notification arrives on the next open. This is a platform limit, not a defect found in Birdi.
- **Reboot behavior: not tested.**
- **Burst timing:** per-alarm clock times and lateness for the 5 alarms were not captured (all 5 rang).
- **Which tone played** for the PCM WAV, Library/Sounds little-endian CAF and Library/Sounds AAC variants (each only "rang") was not captured.
- **Whether the 20 s big-endian CAF loops, and whether the 45 s file is cut off after 10 s:** not captured (the user stopped both at about 10 s).
- **Scheduled-alarm limit:** found none up to the probe's cap of 200, and it was run with 0 Birdi alarms scheduled, so it does not show the limit with real alarms present.
- **Wake-Up Check "I'm up" button on the notification:** whether it keeps the follow-up quiet was not reported. The notification tap in each state (closed, backgrounded, open) was not reported separately.
- **Prompt presentation:** largest text size, VoiceOver, the alarm alert over the prompt and a cold launch from a tap were not reported.
- All measurements are for iOS 27.2.1, not iOS 26.

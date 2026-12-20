# API Coverage: Phase 1 (AlarmKit, App Store Connect, UserNotifications, BackgroundTasks)

> Full coverage by default. Opt-outs are explicit, reasoned decisions.

## AlarmKit (iOS 26)

| capability | decision | reason |
|---|---|---|
| authorization (requestAuthorization, authorizationState, authorizationUpdates) | INTEGRATE | plans 01-09, 01-12 |
| schedule fixed date (Alarm.Schedule.fixed) | INTEGRATE | plan 01-09 |
| schedule relative or weekly repeat (Alarm.Schedule.relative) | OPT-OUT | DEC-01: repeats are materialized as fixed one-shot occurrences so DST and time zone math stays in Linux-tested BirdiCore |
| cancel(id:) | INTEGRATE | plans 01-09, 01-11 |
| stop(id:) | OPT-OUT | not needed: the system stop button stops a ringing alarm; Birdi never silences a ringing alarm from code |
| alarms (current list) | INTEGRATE | reconcile and orphan cleanup, plans 01-09, 01-11 |
| alarmUpdates | INTEGRATE | dismissal and one-time disable detection, plans 01-09, 01-11 |
| countdown presentation, pause and resume | OPT-OUT | Birdi has no snooze or countdown; fixed alarms only |
| secondary button and secondaryIntent | OPT-OUT | not needed in Phase 1: no snooze or open-app button on the alert |
| custom stopIntent | OPT-OUT | not needed yet: Phase 1 uses the system stop; challenge-gated stopping belongs to the later Heavy Sleeper phase |
| alert sound named file (AlertSound.named) | INTEGRATE | plan 01-09, measured by the device spike in plans 01-15 and 01-16 |
| alert sound default (AlertSound.default) | INTEGRATE | fallback when a tone is missing, plan 01-09 |
| AlarmAttributes metadata and tint color | INTEGRATE | BirdiAlarmMetadata, plans 01-06, 01-09 |
| widget presentation (ActivityConfiguration for AlarmAttributes) | INTEGRATE | Lock Screen, Dynamic Island and StandBy, plans 01-06, 01-10 |
| AlarmError.maximumLimitReached handling | INTEGRATE | plan 01-09, limit measured in plan 01-16 |

## App Store Connect (Team API key via xcodebuild)

| capability | decision | reason |
|---|---|---|
| automatic signing and provisioning (-allowProvisioningUpdates with API key) | INTEGRATE | plan 01-08 |
| build upload to TestFlight (exportArchive, destination upload) | INTEGRATE | plan 01-08 |
| app record creation | OPT-OUT | Apple forbids creating apps through the API; the user creates the record on the website (plan 01-08 checkpoint) |
| bundle ID registration through the API | OPT-OUT | one-way IDs are confirmed by the user and registered in the developer portal before the first archive (plan 01-08 checkpoint) |
| TestFlight testers and groups through the API | OPT-OUT | not needed: one internal tester, added once by the user on the website |
| build processing status and test notes through the API | OPT-OUT | not needed yet: the upload result is the CI signal and the user installs from TestFlight |
| App Store review submission | OPT-OUT | explicitly out of scope for Phase 1: TestFlight builds only |

## UserNotifications

| capability | decision | reason |
|---|---|---|
| requestAuthorization (alert, sound) | INTEGRATE | just-in-time from the Wake-Up Check toggle, plan 01-14 |
| local notification with time interval trigger | INTEGRATE | plan 01-14 |
| categories and actions (WAKE_UP_CHECK, IM_UP, NOT_YET) | INTEGRATE | plan 01-14; NOT_YET added in plan 01-20 (a non-foreground action that only dismisses) |
| delegate didReceive and willPresent | INTEGRATE | plan 01-14 |
| pending request listing and removal | INTEGRATE | plan 01-14 |
| remote push notifications | OPT-OUT | Birdi has no server and sends no network traffic (DEC-13) |
| provisional authorization | OPT-OUT | D-08 asks just-in-time with a full prompt so the check can alert when needed |
| critical alerts | OPT-OUT | needs a special Apple entitlement; AlarmKit already provides the loud alarm |

## BackgroundTasks

| capability | decision | reason |
|---|---|---|
| BGAppRefreshTask (daily window top-up) | INTEGRATE | plan 01-12; the last request time, earliest start and accepted or refused result are shown in Previews and tests (quick task after plan 01-20) |
| BGProcessingTask | OPT-OUT | not needed: no long-running background work in Phase 1 |
| UIApplication.backgroundRefreshStatus (read only) | INTEGRATE | plan 01-20, shown in Settings, Diagnostics, Previews and tests |
| waking Birdi on a time zone change | OPT-OUT | no API Birdi uses wakes a suspended app on a time zone change; the alternatives need a location permission or a server, which D-08 and DEC-13 rule out; not checked on a device |

---
status: complete
phase: 01-core-alarm-engine-local-data
source: [01-VERIFICATION.md]
started: 2026-12-19T09:00:00Z
updated: 2026-12-19T09:00:00Z
---

## Current Test

number: 1
name: Success criterion 5 unopened-app check: weekday alarm, Birdi not opened for 3 or more days
expected: |
  Alarm rings every morning at the chosen time
awaiting: none (all items skipped by the user, see Deferred Follow-Ups)

## Tests

### 1. Success criterion 5 unopened-app check: weekday alarm, Birdi not opened for 3 or more days
expected: Alarm rings every morning at the chosen time
result: skipped
reason: skipped by the user (multi-day check) or optional (non-main deploy dispatch); not verified

### 2. Success criterion 5 ring in the new zone: change the zone to one whose clock has not passed the alarm time, open Birdi, wait
expected: Alarm rings at the same wall-clock time in the new zone
result: passed
note: reported by the user: it rings at the new zone's wall-clock time, but only after Birdi was opened to register the zone change (iOS gives Birdi no wake-up on a zone change; review finding WR-08, a platform limit)

### 3. Reboot with a pending alarm
expected: Alarm still rings
result: passed
note: reported by the user: the alarm survived the reboot and rang

### 4. Tap 'I'm up' on the Wake-Up Check notification itself (app closed, backgrounded, open)
expected: Follow-up alarm stays quiet and the check is recorded as passed
result: passed
note: reported by the user on TestFlight build 7: the follow-up alarm stayed quiet; the states tried (closed, backgrounded, open) were not itemised

### 5. Wake-Up Check prompt: largest text size, VoiceOver, and the follow-up alarm's own alert appearing over an open prompt
expected: Prompt is readable and operable; the alarm alert is not hidden by the prompt
result: passed
note: reported by the user on build 7 as working at the largest text size; VoiceOver and the alarm alert over an open prompt were not itemised

### 6. Time zone notice: banner dismiss, and no duplicate notice when Birdi is reopened
expected: Dismissed notice stays dismissed; reopening does not repeat it
result: passed
note: reported by the user: the banner does not come back and does not notify twice

### 7. Deploy gate: confirm the TestFlight job is skipped on a manual dispatch from a non-main branch (optional, one run)
expected: All three jobs skipped, no secret read
result: skipped
reason: skipped by the user (multi-day check) or optional (non-main deploy dispatch); not verified

## Summary

total: 7
passed: 5
issues: 0
pending: 0
skipped: 2
blocked: 0

## Gaps

## Deferred Follow-Ups

Phase 1 was closed with these items pending by the user's decision on 2026-12-19. Item 1 was skipped by the user's choice and stays pending until they ask for it. Review findings WR-01, WR-03, WR-04, WR-05, WR-08 and IN-01 to IN-07 (see 01-REVIEW.md) are deferred to later phases.

## Other device results (not UAT items)

- Build 7: the time zone notification stays in Notification Center.
- Build 8: the "Not yet" action on the notification and the Previews and tests screen worked.
- Build 8, Background refresh block: the iOS setting reads on for Birdi, Birdi's refresh has never run, and iOS told Birdi the time zone changed only when Birdi came to the front. So iOS gave Birdi no wake-up on a zone change.

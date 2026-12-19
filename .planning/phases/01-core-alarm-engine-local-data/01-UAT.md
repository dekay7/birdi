---
status: testing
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
awaiting: user response

## Tests

### 1. Success criterion 5 unopened-app check: weekday alarm, Birdi not opened for 3 or more days
expected: Alarm rings every morning at the chosen time
result: [pending]

### 2. Success criterion 5 ring in the new zone: change the zone to one whose clock has not passed the alarm time, open Birdi, wait
expected: Alarm rings at the same wall-clock time in the new zone
result: [pending]

### 3. Reboot with a pending alarm
expected: Alarm still rings
result: [pending]

### 4. Tap 'I'm up' on the Wake-Up Check notification itself (app closed, backgrounded, open)
expected: Follow-up alarm stays quiet and the check is recorded as passed
result: [pending]

### 5. Wake-Up Check prompt: largest text size, VoiceOver, and the follow-up alarm's own alert appearing over an open prompt
expected: Prompt is readable and operable; the alarm alert is not hidden by the prompt
result: [pending]

### 6. Time zone notice: banner dismiss, and no duplicate notice when Birdi is reopened
expected: Dismissed notice stays dismissed; reopening does not repeat it
result: [pending]

### 7. Deploy gate: confirm the TestFlight job is skipped on a manual dispatch from a non-main branch (optional, one run)
expected: All three jobs skipped, no secret read
result: [pending]

## Summary

total: 7
passed: 0
issues: 0
pending: 7
skipped: 0
blocked: 0

## Gaps

## Deferred Follow-Ups

Phase 1 was closed with these items pending by the user's decision on 2026-12-19. Item 1 was skipped by the user's choice and stays pending until they ask for it. Review findings WR-01, WR-03, WR-04, WR-05, WR-08 and IN-01 to IN-07 (see 01-REVIEW.md) are deferred to later phases.

---
status: testing
phase: 02-sunrise-engine-audio
source: [02-VERIFICATION.md]
started: 2026-12-22T19:18:00Z
updated: 2026-12-22T19:18:00Z
---

## Current Test

number: 1
name: (02-01) Not blocking, done by the user on a build the user chooses to deploy: tap Start Bedside Mode, see black with a dim red clock, swipe up, see the old brightness back and the phone auto-locks again after the usual delay.
expected: |
  Black screen, dim red clock, old brightness and auto-lock back after swipe up.
awaiting: user response

## Tests

### 1. (02-01) Not blocking, done by the user on a build the user chooses to deploy: tap Start Bedside Mode, see black with a dim red clock, swipe up, see the old brightness back and the phone auto-locks again after the usual delay.
expected: Black screen, dim red clock, old brightness and auto-lock back after swipe up.
result: [pending]

### 2. (02-01) Not blocking, done by the user on a deployed build: in Bedside Mode pull down Control Center and close it (Bedside stays), then go Home (brightness comes back).
expected: Bedside Mode survives Control Center. Under D-23 the brightness comes back at once or at the next open.
result: [pending]

### 3. (02-04) Not blocking, on a deployed build: tap the Bedside screen, the clock brightens with the alarm time and Swipe up to exit for about 5 seconds, then fades back.
expected: Peek shows for about 5 seconds and fades.
result: [pending]

### 4. (02-04) Not blocking, on a deployed build: start Bedside Mode on an alarm a few minutes away with sunrise on; once inside the window a tap shows I'm Up (Turn Off Alarm); tapping it leaves Bedside Mode and the alarm does not ring.
expected: The alarm does not ring.
result: [pending]

### 5. (02-05) Not blocking, on a deployed build: start Bedside Mode on an alarm 2 minutes away, let it ring, tap Stop on AlarmKit's banner; Bedside Mode closes and the brightness comes back.
expected: Bedside Mode closes and the old brightness is back.
result: [pending]

### 6. (02-06) Not blocking: `ffplay -nodisp -loop 0 Birdi/Resources/Sounds/gentle_birds.m4a` for two passes, no click at the seam.
expected: No click at the seam.
result: [pending]

### 7. (02-06) Not blocking, on a deployed build: set an alarm with each replaced tone one minute out and let it ring; the tone plays (not the system default) and loops until stopped.
expected: The chosen tone plays and loops. No tone was replaced; both were kept.
result: [pending]

### 8. (02-06) Not blocking: play each loop with `ffplay -nodisp -loop 0` for two passes and confirm no click at the seam.
expected: No click. 02-SOUNDS.md also flags morning_forest for hiss (29.7 dB of gain).
result: [pending]

### 9. (02-07) Not blocking, on a deployed build: a 10 minute sunrise alarm, Bedside Mode on, the screen goes from black through deep orange to soft white at full brightness right as the alarm rings.
expected: Full brightness at the ring.
result: [pending]

### 10. (02-08) Not blocking, on a deployed build: Bedside Mode on an alarm 2 minutes out; at the ring the Active Alarm view appears over the sunrise with AlarmKit's banner; Slide to Wake stops the ring and the old brightness returns.
expected: View appears, slide stops the ring, brightness returns.
result: [pending]

### 11. (02-08) Not blocking, on a deployed build: with Birdi open and no Bedside Mode, let an alarm ring; the Active Alarm view appears; tap Stop on AlarmKit's banner and the view closes.
expected: The view closes.
result: [pending]

### 12. (02-08) Not blocking, on a deployed build: Settings, Diagnostics, Previews and tests, Show the Active Alarm screen; with VoiceOver on, double tap Slide to Wake closes it.
expected: Double tap closes it.
result: [pending]

### 13. (02-09) Not blocking, on a deployed build: Bedside Mode on a 10 minute sunrise alarm with Gentle birds; the sound rises from silence with the light, goes quiet in about a second as the alarm tone starts. Note whether iOS showed a microphone prompt or an orange dot; if it did, tell Claude so the user-approved fallback (.playback plus a Bluetooth warning) can be planned.
expected: Smooth fade in, fade out at the ring.
result: [pending]

### 14. (02-09) Not blocking, on a deployed build: with Bluetooth earbuds connected but in their case, the pre-alarm sound plays from the phone speaker; call the phone during the window, the sound pauses, hang up before the alarm time and it comes back softly.
expected: Speaker output; pause and resume around the call.
result: [pending]

### 15. (02-10) Not blocking, on a deployed build with Low Power Mode off: leave Bedside Mode running unplugged near 15 percent; it closes on its own and Home shows the paused notice until Dismiss Notice.
expected: Automatic exit with the notice.
result: [pending]

### 16. (02-10) Not blocking, on a deployed build: unplugged, tap Start Bedside Mode and see the warning with Start Bedside Mode and Don't Start; with the volume all the way down see Volume is very low.
expected: Both warnings appear.
result: [pending]

### 17. (02-11) Not blocking, on a TestFlight build: start Bedside Mode, then swipe home. Note whether the old brightness comes back at once. If not, open Birdi and check that it comes back then. Tell Claude which of the two happened: it shows whether iOS accepts a brightness write from the background.
expected: The old brightness is back at once or at the next open.
result: [pending]

### 18. (02-12) Not blocking, on a TestFlight build, well before the sunrise window: with Bedside Mode on, have someone call you. Answer from the banner and minimize the call. The Bedside clock stays and the call goes on. Hang up, swipe up, and the old brightness is back.
expected: Bedside Mode stays on through the call.
result: [pending]

### 19. (02-12) Not blocking, on the same build: set incoming calls to Full Screen in the iPhone's Phone settings and repeat. Answer on the full-screen call view, minimize it and go back to Birdi. Bedside Mode is still on. Note whether the call screen was bright enough to use, and whether a pre-alarm sound ever played over a call.
expected: Bedside Mode is still on and no sound plays over the call.
result: [pending]

### 20. Open the alarm editor, then Settings, and let an alarm ring while each sheet is up.
expected: The Active Alarm view appears.
result: [pending]

### 21. With VoiceOver on, start Bedside Mode and wait more than 30 seconds into the sunrise.
expected: Exit Bedside Mode and Show I'm Up are still reachable.
result: [pending]

### 22. Ring in Bedside Mode and stop the alarm from the Lock Screen.
expected: After unlock, Birdi shows no Bedside cover and the old brightness is back.
result: [pending]

### 23. Install over the Phase 1 build, keeping existing alarms, especially any with Rising Tone, Bright Birdsong or Light Wind.
expected: Each still rings and Bedside Mode plays a sound.
result: [pending]

### 24. While the pre-alarm sound is playing, take or place a call, minimize it, leave Birdi, hang up before the alarm time and return.
expected: The sound comes back.
result: [pending]

## Summary

total: 24
passed: 0
issues: 0
pending: 24
skipped: 0
blocked: 0

## Gaps

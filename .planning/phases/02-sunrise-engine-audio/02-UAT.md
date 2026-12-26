---
status: complete
phase: 02-sunrise-engine-audio
source: [02-VERIFICATION.md]
started: 2026-12-22T19:18:00Z
updated: 2026-12-26T05:10:09.274Z
---

## Current Test

[testing complete]

## Tests

### 1. (02-01) Not blocking, done by the user on a build the user chooses to deploy: tap Start Bedside Mode, see black with a dim red clock, swipe up, see the old brightness back and the phone auto-locks again after the usual delay.
expected: Black screen, dim red clock, old brightness and auto-lock back after swipe up.
result: pass

### 2. (02-01) Not blocking, done by the user on a deployed build: in Bedside Mode pull down Control Center and close it (Bedside stays), then go Home (brightness comes back).
expected: Bedside Mode survives Control Center. The screen brightens while Control Center is open and dims when it closes. Going Home brings the old brightness back at once.
result: issue
reported: "the brightness comes back but not fully to what was before entering bedside mode"
severity: minor

### 3. (02-04) Not blocking, on a deployed build: tap the Bedside screen, the clock brightens with the alarm time and Swipe up to exit for about 5 seconds, then fades back.
expected: Peek shows for about 5 seconds and fades.
result: pass

### 4. (02-04) Not blocking, on a deployed build: start Bedside Mode on an alarm a few minutes away with sunrise on; once inside the window a tap shows I'm Up (Turn Off Alarm); tapping it leaves Bedside Mode and the alarm does not ring.
expected: The alarm does not ring.
result: pass

### 5. (02-05) Not blocking, on a deployed build: start Bedside Mode on an alarm 2 minutes away, let it ring, tap Stop on AlarmKit's banner; Bedside Mode closes and the brightness comes back.
expected: Bedside Mode closes and the old brightness is back.
result: pass

### 6. (02-06) Not blocking: `ffplay -nodisp -loop 0 Birdi/Resources/Sounds/gentle_birds.m4a` for two passes, no click at the seam.
expected: No click at the seam.
result: pass

### 7. (02-06) Not blocking, on a deployed build: set an alarm with each replaced tone one minute out and let it ring; the tone plays (not the system default) and loops until stopped.
expected: The chosen tone plays and loops. No tone was replaced; both were kept.
result: pass

### 8. (02-06) Not blocking: play each loop with `ffplay -nodisp -loop 0` for two passes and confirm no click at the seam.
expected: No click. 02-SOUNDS.md also flags morning_forest for hiss (29.7 dB of gain).
result: pass

### 9. (02-07) Not blocking, on a deployed build: a 10 minute sunrise alarm, Bedside Mode on, the screen goes from black through deep orange to soft white at full brightness right as the alarm rings.
expected: Full brightness at the ring.
result: pass

### 10. (02-08) Not blocking, on a deployed build: Bedside Mode on an alarm 2 minutes out; at the ring the Active Alarm view appears over the sunrise with AlarmKit's banner; Slide to Wake stops the ring and the old brightness returns.
expected: View appears, slide stops the ring, brightness returns.
result: pass

### 11. (02-08) Not blocking, on a deployed build: with Birdi open and no Bedside Mode, let an alarm ring; the Active Alarm view appears; tap Stop on AlarmKit's banner and the view closes.
expected: The view closes.
result: pass

### 12. (02-08) Not blocking, on a deployed build: Settings, Diagnostics, Previews and tests, Show the Active Alarm screen; with VoiceOver on, double tap Slide to Wake closes it.
expected: Double tap closes it.
result: skipped
reason: "Deferred follow-up: set aside by the user on 2026-12-26 until the app is complete (was skipped; not verified)"

### 13. (02-09) Not blocking, on a deployed build: Bedside Mode on a 10 minute sunrise alarm with Gentle birds; the sound rises from silence with the light, goes quiet in about a second as the alarm tone starts. Note whether iOS showed a microphone prompt or an orange dot; if it did, tell Claude so the user-approved fallback (.playback plus a Bluetooth warning) can be planned.
expected: Smooth fade in, fade out at the ring.
result: pass

### 14. (02-09) Not blocking, on a deployed build: with Bluetooth earbuds connected but in their case, the pre-alarm sound plays from the phone speaker; call the phone during the window, the sound pauses, hang up before the alarm time and it comes back softly.
expected: Speaker output; pause and resume around the call.
result: pass

### 15. (02-10) Not blocking, on a deployed build with Low Power Mode off: leave Bedside Mode running unplugged near 15 percent; it closes on its own and Home shows the paused notice until Dismiss Notice.
expected: Automatic exit with the notice.
result: skipped
reason: "Deferred follow-up: set aside by the user on 2026-12-26 until the app is complete (was blocked; not verified)"

### 16. (02-10) Not blocking, on a deployed build: unplugged, tap Start Bedside Mode and see the warning with Start Bedside Mode and Don't Start; with the volume all the way down see Volume is very low.
expected: Both warnings appear.
result: pass

### 17. (02-11) Not blocking, on a TestFlight build: start Bedside Mode, then swipe home. Note whether the old brightness comes back at once. If not, open Birdi and check that it comes back then. Tell Claude which of the two happened: it shows whether iOS accepts a brightness write from the background.
expected: The old brightness is back at once or at the next open.
result: issue
reported: "im on a facetime call right now with the alarm running in the background. [...] also, the brightness does not reset when i leave the app during the bedside sunrise mode. it inly resets if i reopen the birdi app and dismiss the sunrise screen"
severity: major

### 18. (02-12) Not blocking, on a TestFlight build, well before the sunrise window: with Bedside Mode on, have someone call you. Answer from the banner and minimize the call. The Bedside clock stays and the call goes on. Hang up, swipe up, and the old brightness is back.
expected: Bedside Mode stays on through the call.
result: pass

### 19. (02-12) Not blocking, on the same build: set incoming calls to Full Screen in the iPhone's Phone settings and repeat. Answer on the full-screen call view, minimize it and go back to Birdi. Bedside Mode is still on. Note whether the call screen was bright enough to use, and whether a pre-alarm sound ever played over a call.
expected: Bedside Mode is still on, and the pre-alarm sound comes back during the call when iOS allows it.
result: pass
note: "Listed expectations met. The call screen was bright enough to use for me at least. The pre alarm sound did not play during the call with it minimized, unfortunately, but after hanging up, it resumed."
reported: "when the birdi app is open and in bedside mode, for some reason, whenever I answer the call, it doesn't show in the dynamic island like I'd expect (with the duration of the call and the phone icon, instead it just shows the yellow mic icon and doesn't indicate that I am on a call."
decision: "Leave it: the user accepts that Bedside Mode does not show calls in the Dynamic Island. See .planning/debug/call-not-shown-in-dynamic-island.md"

### 20. Open the alarm editor, then Settings, and let an alarm ring while each sheet is up.
expected: The Active Alarm view appears.
result: issue
reported: "active alarm screen did not show up in the alarm editor. the alarm screen did not show up in the settings."
severity: major

### 21. With VoiceOver on, start Bedside Mode and wait more than 30 seconds into the sunrise.
expected: Exit Bedside Mode and Show I'm Up are still reachable.
result: skipped
reason: "Deferred follow-up: set aside by the user on 2026-12-26 until the app is complete (was skipped; not verified)"

### 22. Ring in Bedside Mode and stop the alarm from the Lock Screen.
expected: After unlock, Birdi shows no Bedside cover and the old brightness is back.
result: pass
note: "pressing the side button does silence the alarm but it shows in the notification center on the lock screen, which if i clear, it dismisses the alarm. bedside screen disappeared after i opened the app up and the old brightness did come back"

### 23. Install over the Phase 1 build, keeping existing alarms, especially any with Rising Tone, Bright Birdsong or Light Wind.
expected: Each still rings and Bedside Mode plays a sound.
result: skipped
reason: "Deferred follow-up: set aside by the user on 2026-12-26 until the app is complete (was skipped; not verified)"

### 24. While the pre-alarm sound is playing, take or place a call, minimize it, leave Birdi, hang up before the alarm time and return.
expected: The sound comes back.
result: pass

### 25. (02-13) Not blocking, on a TestFlight build, with Auto-Brightness on as usual: set the brightness to about half and note the Control Center slider. Start Bedside Mode, wait 5 seconds and swipe home. Look at the brightness on the Home Screen and at the slider before you open Birdi again.
expected: The old brightness is back on the Home Screen at once. If it is only a little off, repeat with Auto-Brightness off (Settings, Accessibility, Display and Text Size) and say whether that changes it.
result: pass

### 26. (02-13) Not blocking, same build: during the sunrise, with a phone or FaceTime call running, swipe home, then open Birdi again.
expected: The old brightness is back on the Home Screen while the call goes on. Back in Birdi, the sunrise continues at its level for that time.
result: pass
retest: "pass, 2026-12-26, build from 1944f68 (D-25)"
reported: "The sounds are playing in sunrise during the call now, and yes the old brightness is back. quick question though, when ending the call and returning to birdi, the bedside mode seems to get stopped and exits. I have to re-enter it when swiping back to birdi"
severity: major
correction: "nevermind, it didn't exit. only when I go to the home screen, and then open the app switcher, and then switch back to birdi, does the sunrise disappear, and then i have to enter bedside mode again."

### 27. (02-13) Not blocking, same build: in Bedside Mode open and close Control Center. Then let the alarm ring with Bedside Mode open.
expected: The screen brightens while Control Center is open and dims again after it. Bedside Mode stays on. At the ring the screen stays at full brightness; tell Claude if AlarmKit's banner makes it drop.
result: pass

### 28. (02-14) Not blocking, on a TestFlight build: set an alarm two minutes out. Tap + to add another alarm, type a label and leave the keyboard open until the alarm rings. Slide to Wake, then look at the editor.
expected: The Active Alarm view covers the editor and the keyboard is gone. After the slide the ring stops and the editor is still open with the label you typed. Save works.
result: pass

### 29. (02-14) Not blocking, same build: let an alarm ring with Settings open, once on Alarms Home with nothing open, and once in Bedside Mode. Stop one of them on AlarmKit's banner instead of sliding.
expected: The Active Alarm view appears each time and goes away when the alarm stops. In Bedside Mode it fades in over the sunrise, and the old brightness is back after the slide.
result: pass

### 30. (02-15) Not blocking, on a TestFlight build, with a helper on another phone: Bedside Mode on, in the last 10 minutes of a sunrise with a pre-alarm sound. Have the helper call you. Answer, minimize the call and stay in Birdi for a minute, once with the phone at your ear and once on speaker. Repeat once with FaceTime.
expected: The sound pauses as the call comes in and is back within about 5 seconds. Tell Claude: can you hear it, does it come from the earpiece or the speaker, does the call stay clear and on the output you chose, and does the helper hear the sound? If it never comes back during the call, iOS refused, and it should return after you hang up.
result: pass
reported: "pass yes!"

### 31. (02-15) Not blocking, same build: stay on a call in Bedside Mode until the alarm rings.
expected: The pre-alarm sound is gone within about a second of the ring, and Slide to Wake works. Note whether you hear the alarm during the call.
result: pass
reported: "pass"

### 32. (02-15) Not blocking, same build: with the sound playing during a call, go to the Home Screen, wait 10 seconds, return to Birdi, then hang up before the alarm time. If you have Bluetooth earbuds, do it once with them connected but in their case.
expected: No sound on the Home Screen. It returns with Birdi, and after the call it plays from the speaker.
result: pass
reported: "pass"

## Summary

total: 32
passed: 25
issues: 3
pending: 0
skipped: 4
blocked: 0

## Gaps

- gap_id: G-02-2
  truth: "Bedside Mode survives Control Center. Under D-23 the brightness comes back at once or at the next open."
  status: resolved
  resolved_by: 02-13-PLAN.md
  resolved_at: 2026-12-25
  reason: "User reported: the brightness comes back but not fully to what was before entering bedside mode"
  severity: minor
  test: 2
  root_cause: "Inconclusive. Birdi writes the saved level once, at .background. Most likely iOS does not fully apply that write (or Auto-Brightness moves it); needs a device check."
  artifacts:
    - path: "Birdi/Services/BedsideSession.swift"
    - path: "Birdi/Services/ScreenControlling.swift"
  missing:
    - "User approved: restore the brightness whenever Birdi stops being active, with or without a call, and dim again on return. Accepted: Control Center brightens the screen. Confirm on device"
    - "User added: even without a call, brightness was not properly restored until Birdi was opened again"
  debug_session: ".planning/debug/brightness-partially-restored.md"

- gap_id: G-02-17
  truth: "The old brightness is back at once or at the next open."
  status: resolved
  resolved_by: 02-13-PLAN.md
  resolved_at: 2026-12-25
  reason: "User reported: im on a facetime call right now with the alarm running in the background. [...] also, the brightness does not reset when i leave the app during the bedside sunrise mode. it inly resets if i reopen the birdi app and dismiss the sunrise screen"
  severity: major
  test: 17
  root_cause: "During a call Bedside Mode is suspended, not ended. The single restore write at .background did not take effect, and reopening resumes and dims again (D-24), skipping the D-23 restore."
  artifacts:
    - path: "Birdi/Services/BedsideCoordinator.swift"
    - path: "Birdi/Services/BedsideSession.swift"
  missing:
    - "User approved: restore the brightness when Birdi stops being active while a call is active or has interrupted the sound, dim again on return (amends D-23). Confirm on device"
  debug_session: ".planning/debug/brightness-not-restored-on-leave.md"

- gap_id: G-02-20
  truth: "The Active Alarm view appears."
  status: resolved
  resolved_by: 02-14-PLAN.md
  resolved_at: 2026-12-25
  reason: "User reported: active alarm screen did not show up in the alarm editor. the alarm screen did not show up in the settings."
  severity: major
  test: 20
  root_cause: "The Active Alarm fullScreenCover is attached at the app root, so it is not presented while a Home sheet (editor or Settings) is up (review finding WR-07)."
  artifacts:
    - path: "Birdi/Views/Bedside/BedsideCover.swift"
    - path: "Birdi/App/BirdiApp.swift"
    - path: "Birdi/Views/Home/AlarmsHomeView.swift"
  missing:
    - "User chose: show the Active Alarm on top of whatever is open, keeping unsaved edits"
  debug_session: ".planning/debug/active-alarm-view-missing-under-sheets.md"

- gap_id: G-02-19
  truth: "The pre-alarm sound keeps playing during a phone call."
  status: resolved
  resolved_by: 02-15-PLAN.md
  resolved_at: 2026-12-25
  reason: "User reported: I actually want the background sound to play even during the call. Yes, I like your brightness fix though."
  severity: major
  test: 19
  root_cause: "Not a defect in the build: AUD-03 and D-16 specify that a call pauses the loop. The user changed this on 2026-12-24. Whether iOS lets Birdi play during a call is unproven and needs a device test."
  artifacts:
    - path: "Birdi/Services/AudioEngine.swift"
  missing:
    - "Try to keep the loop playing during a call; verify on device; amend AUD-03 and D-16"
  debug_session: ""

- gap_id: G-02-26
  truth: "The old brightness is back on the Home Screen while the call goes on. Back in Birdi, the sunrise continues at its level for that time."
  status: resolved
  resolved_by: 1944f68 (D-25)
  resolved_at: 2026-12-26
  reason: "User corrected the first report (ending the call does not exit Bedside Mode): nevermind, it didn't exit. only when I go to the home screen, and then open the app switcher, and then switch back to birdi, does the sunrise disappear, and then i have to enter bedside mode again."
  severity: major
  test: 26
  artifacts: []
  missing: []

## Deferred Follow-Ups

- test: 1
  idea: "swiping up makes the bedside mode go away, but when it goes away it goes down which is the opposite direction of the swipe. can we fix this later?"
  deferred_at: 2026-12-22
- test: 5
  idea: "for some reason the alarm volumes have been less than that of the backgriund noise, which is fine but is the alarm volume separate? we might have to include a slider for this in the app"
  deferred_at: 2026-12-22

- test: 12
  idea: "VoiceOver: double tap Slide to Wake closes the Active Alarm screen"
  deferred_at: 2026-12-26

- test: 15
  idea: "Bedside Mode closes itself near 15% battery and Home shows the paused notice"
  deferred_at: 2026-12-26

- test: 21
  idea: "VoiceOver: exit controls stay reachable during the sunrise"
  deferred_at: 2026-12-26

- test: 23
  idea: "Updating over an old build keeps alarms with removed sounds working"
  deferred_at: 2026-12-26

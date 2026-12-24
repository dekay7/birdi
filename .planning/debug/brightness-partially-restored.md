---
status: investigating
trigger: "Investigate issue: brightness-partially-restored. Bedside Mode survives Control Center. Under D-23 the brightness comes back at once or at the next open."
created: 2026-12-24T22:37:32Z
updated: 2026-12-24T22:37:32Z
---

## Current Focus

hypothesis: (leading, NOT confirmed) The restore written at scene .background does not fully take effect on the phone, and the partial level the user saw is iOS's own doing (Auto-Brightness or a cut-short write), not a value Birdi wrote.
test: Device check below. Linux cannot show what iOS does with a write made off the foreground.
expecting: see Device check
next_action: Ask the user to run the device check (no code change, TestFlight build 10).
bug_class: unknown until the device check (Birdi's own code path is deterministic)
candidate_causes:
  - "environment: the .background write is dropped or only partly applied (leading)"
  - "environment/config: Auto-Brightness moves the level after leaving, or the value read at entry differs from what the person saw"
  - "data: a value kept from an earlier exit was written at an earlier open, so a lower value was saved as the original (possible, needs a precondition)"
and_gate: "Possibly yes. A partial level needs something outside Birdi's code on top of the leaving path, because no path in the code writes an in-between value in test 2's sequence."

## Device check

1. Settings, Accessibility, Display & Text Size: turn Auto-Brightness off.
2. Open Birdi, THEN set the Control Center brightness slider to full.
3. Start Bedside Mode on an alarm hours away, wait 5 seconds, swipe Home. If the Birdi alarm list shows before the Home Screen, the swipe left Bedside Mode in the foreground and the run does not count.
4. Wait 10 seconds on the Home Screen and look at the Control Center slider.
5. Open Birdi and look again. Turn Auto-Brightness back on.

Reading the result:
- Full on the Home Screen: the background write works; the partial level came from Auto-Brightness or a kept value.
- Still at the bottom, full after opening Birdi: iOS dropped the background write.
- Part way, full after opening Birdi: the background write was only partly applied.
- Not full even after opening Birdi: the saved value was wrong.

## Symptoms

expected: In Bedside Mode, pull down and close Control Center (Bedside stays), then go Home: the brightness comes back to what it was before Bedside Mode.
actual: "the brightness comes back but not fully to what was before entering bedside mode"
errors: None reported
reproduction: Test 2 in UAT (TestFlight build 10), after Control Center then going Home
started: Discovered during UAT

## Eliminated

- hypothesis: "Birdi computes or writes an in-between value in this sequence."
  evidence: "takeScreen() saves the reading taken at entry; restoreScreen() writes exactly that number. Harness T1-T3: the panel ends at 0.000 / 0.125 (write dropped) or 0.600 (write applied), never between."
  timestamp: 2026-12-24T22:37Z
- hypothesis: "The Control Center visit changes the saved value or restores early."
  evidence: ".inactive does nothing in BedsideCoordinator.handleScenePhase; the tick writes only with a foreground-active scene; .active with a running, unsuspended session does nothing. Harness T1-T3: saved stays 0.600 across it. What iOS itself does to the level while Control Center is open is not tested."
  timestamp: 2026-12-24T22:37Z
- hypothesis: "The value read at entry, or the write itself, is wrong in every case."
  evidence: "UAT tests 1, 5 and 10 use the same takeScreen()/restoreScreen() and passed; they restore in the foreground. This is by-eye evidence, and Auto-Brightness and ambient light at those moments are unknown."
  timestamp: 2026-12-24T22:37Z

## Evidence

- timestamp: 2026-12-24T22:37Z
  checked: BedsideSession.swift:149-191, 367-373, 456-479; BedsideCoordinator.swift:226-262; ScreenControlling.swift:42-53
  found: Leaving with no call runs exit(.background) -> restoreScreen(), one write of the saved value while off the foreground. It returns false, so the value is kept and written again at the next .active.
  implication: Test 2 is a restore made off the foreground. The comment that iOS may drop such a write is an assumption nobody has verified.
- timestamp: 2026-12-24T22:37Z
  checked: brightness-not-restored-on-leave.md (test 17, during a FaceTime call)
  found: The user reported no restore on leaving, through the same restoreScreen() write at .background.
  implication: Supports the write not taking effect. That run had a call and a suspended session, so it is not the same case.
- timestamp: 2026-12-24T22:37Z
  checked: Apple's UIScreen.brightness documentation page
  found: "Brightness changes remain in effect until the person locks their device, even if the person closes your app before then. The next time the person unlocks the device, the system restores the brightness setting to the original value in Settings or Control Center."
  implication: Says nothing about writes made from the background or about partial application.
- timestamp: 2026-12-24T22:37Z
  checked: 02-RESEARCH.md Pitfall 2
  found: The Auto-Brightness interaction with save and restore is marked [ASSUMED], to be checked on device.
  implication: Auto-Brightness has not been tested either way; nothing in UAT records whether it was on.
- timestamp: 2026-12-24T22:37Z
  checked: Linux harness (podman swift:6.2), unmodified BedsideCoordinator, BedsideSession, SunriseEngine; harness in the session scratchpad (harness-t2)
  found: |
    T1 write dropped, clock screen: 0.600 -> 0.000 -> Control Center 0.000 -> Home 0.000 -> next open 0.600.
    T2 write applied: Home 0.600, next open 0.600.
    T3 write dropped, in sunrise: Home 0.125, next open 0.600.
    T4 earlier Home exit kept 0.300, person then set 0.800, opened Birdi: Birdi wrote 0.300 at open, and the next run saved and restored 0.300.
  implication: No in-between value in test 2's sequence. T4 is the accepted D-23 trade-off and can look like "not fully" if an earlier run was left by Home and the level had since gone up.

## Resolution

root_cause: Not settled. Leading explanation is in Current Focus; the device check decides it.
fix: not applied (find_root_cause_only)
verification:
files_changed: []

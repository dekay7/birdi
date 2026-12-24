---
status: diagnosed
trigger: "brightness-not-restored-on-leave. The old brightness is back at once or at the next open."
created: 2026-12-24T22:30:00Z
updated: 2026-12-24T22:50:00Z
---

## Current Focus

hypothesis: Confirmed. With a call active, leaving Birdi suspends Bedside Mode; the one restore write made off the foreground did not take effect on the phone, and reopening resumes (re-dims) Bedside Mode instead of restoring.
test: Done (Linux harness around the unmodified BedsideCoordinator.swift, BedsideSession.swift, SunriseEngine.swift, real BirdiCore).
expecting: n/a
next_action: Return diagnosis. A fix needs a user decision on D-23 / D-24.
bug_class: Bohrbug (deterministic code path); whether iOS accepts a given brightness write is device-only
candidate_causes:
  - "code: D-24 suspend/resume path re-dims on return (confirmed)"
  - "environment: the brightness write made at .background does not take effect (confirmed by the user's observation only; not reproducible here)"
  - "environment/code: .background never reaches the coordinator (not supported, see Eliminated)"
  - "code: isAudioInterrupted stuck true without a call (not needed for this report, see Eliminated)"
and_gate: "yes. A call at the moment of leaving (session suspended, not ended) AND the background write not taking effect."

## Symptoms

expected: After swiping home from Bedside Mode, the old brightness is back at once or at the next open (D-23).
actual: "im on a facetime call right now with the alarm running in the background. [...] also, the brightness does not reset when i leave the app during the bedside sunrise mode. it inly resets if i reopen the birdi app and dismiss the sunrise screen"
errors: None reported
reproduction: Test 17 in UAT (observed during a FaceTime call, TestFlight build 10)
started: Discovered during UAT

## Eliminated

- hypothesis: ".background is never delivered to BedsideCoordinator, so the session just keeps running (harness S6 gives the same symptom with no call)."
  evidence: "UAT test 2 (no call) reports brightness coming back after going Home, which needs the .background exit path. Not ruled out for the FaceTime moment itself, which only a device can show."
  timestamp: 2026-12-24T22:48Z
- hypothesis: "A stuck isAudioInterrupted flag, without a call, keeps the session alive."
  evidence: "The report was made during a FaceTime call, so hasActiveCall alone selects suspend(). The flag does select the same path (harness S4) but is not needed to explain the report."
  timestamp: 2026-12-24T22:48Z
- hypothesis: "The lead as first worded: the dropped write alone explains both halves."
  evidence: "Harness S5: even when the background write is applied, reopening re-dims. Harness S1: with no call, a dropped write is made good at the next open. The next-open half comes from the resume path, not from the dropped write."
  timestamp: 2026-12-24T22:48Z

## Evidence

- timestamp: 2026-12-24T22:35Z
  checked: BedsideCoordinator.swift:226-262, BedsideSession.swift:174-298 and 472-479, ScreenControlling.swift:48-53
  found: On .background a session is suspended (not exited) when isSuspended, isAudioInterrupted or calls.hasActiveCall. suspend() -> restoreScreen() writes the saved value on the captured screen; setBrightness returns false off the foreground, so the value is kept. On .active with a session, only resumeIfSuspended runs (recoverIfNeeded is skipped and also guards session == nil); before the fire time it calls resume() -> takeScreen() -> applyBrightness(ramp value). .inactive restores nothing (D-23). Resume does not check whether the call is still active.
  implication: While a session is suspended, "restore at next open" (D-23) cannot happen; the next open turns Bedside Mode back on.
- timestamp: 2026-12-24T22:35Z
  checked: 02-CONTEXT.md D-23, D-24; BirdiTests/BedsideCoordinatorTests.swift:243-324
  found: D-24 says leaving during a call suspends and "resumes on return before the alarm time". Tests assert the screen is dimmed again after comeBack() during a call.
  implication: Re-dimming on return is designed and tested behavior, not a regression. D-23 and test 17 were written without the suspended case.
- timestamp: 2026-12-24T22:35Z
  checked: Apple documentation for UIScreen.brightness (developer.apple.com)
  found: "Brightness changes remain in effect until the person locks their device, even if the person closes your app before then."
  implication: If the write at .background does not take, the dim value stays in other apps until Birdi writes again in the foreground or the phone is locked. The page does not say whether a write from the background is accepted.
- timestamp: 2026-12-24T22:47Z
  checked: Linux harness (podman swift:6.2), panel starting at 0.600, sunrise level 0.125. FakeScreen drops off-foreground writes by construction.
  found: |
    S1 no call: leave -> session none, panel 0.125; return -> panel 0.600, saved cleared.
    S2 call: leave -> suspended, panel 0.125; return -> running, panel 0.125; dismiss -> 0.600. Matches the report.
    S3 call ends while away: return still resumes, panel 0.125.
    S4 sound interrupted, no call: same as S2.
    S5 call, write accepted off the foreground: leave -> 0.600; return -> 0.125.
    S6 .background not delivered, no call: session stays running, panel 0.125.
  implication: The suspend path reproduces the report; the no-call path does not.

## Resolution

root_cause: |
  Two conditions together.
  (1) A call was active when Birdi was left, so BedsideCoordinator.handleScenePhase(.background) suspended Bedside Mode instead of ending it (D-24). Reopening runs resume(), which dims again, and the restore-at-next-open path (D-23) is skipped while a session exists. The old brightness returns only when Bedside Mode is dismissed.
  (2) The only restore for leaving is written at .background, after Birdi has left the foreground (D-23 forbids restoring on .inactive), and on the user's phone it did not take effect.
fix: not applied (find_root_cause_only)
verification:
files_changed: []

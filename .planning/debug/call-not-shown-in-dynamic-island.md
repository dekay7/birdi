---
status: diagnosed
trigger: "G-02-19: An answered call shows in the Dynamic Island with its duration while Bedside Mode is on."
created: 2026-12-24T00:00:00Z
updated: 2026-12-24T00:00:00Z
---

## Current Focus

bug_class: Bohrbug (user reports it on every answered call in Bedside Mode)
hypothesis: BedsideView hides the home indicator (persistentSystemOverlays) and the status bar (statusBarHidden); iOS then blanks the Dynamic Island's activities, including the call, and leaves only the orange microphone privacy indicator
test: none possible on this Linux machine; the device check is in Resolution.verification
expecting: a Clock timer in the island vanishes when Bedside Mode starts
next_action: return diagnosis; run the device check before planning a fix
confidence: probable, NOT confirmed on a device

## Symptoms

expected: With Bedside Mode on, an answered and minimized call shows the phone icon and duration in the Dynamic Island.
actual: "when the birdi app is open and in bedside mode, for some reason, whenever I answer the call, it doesn't show in the dynamic island like I'd expect (with the duration of the call and the phone icon, instead it just shows the yellow mic icon and doesn't indicate that I am on a call."
errors: None reported
reproduction: Test 19 in UAT (TestFlight build 10)
started: Discovered during UAT

## Eliminated

- hypothesis: Birdi records from the microphone, and that is what the yellow mic icon shows
  evidence: no AVAudioRecorder, inputNode, installTap, capture session or record-permission request anywhere in Birdi, BirdiWidgets or Packages; the only audio object is an AVAudioPlayer (AudioEngine.swift:57); UAT 13 (sound playing, told to report an orange dot) passed
  timestamp: 2026-12-24
- hypothesis: the CallKit observer interferes with the system's call presentation
  evidence: CallObserver.swift creates a CXCallObserver, sets no delegate and only reads observer.calls; the sole consumer is BedsideCoordinator.handleScenePhase (.background)
  timestamp: 2026-12-24
- hypothesis: Birdi's own alarm Live Activity takes the island from the call
  evidence: AlarmKitEngine.swift:27-38 schedules alert-only .fixed alarms with no countdown presentation, so there is no Birdi activity before the ring
  timestamp: 2026-12-24

## Evidence

- timestamp: 2026-12-24
  checked: .planning/debug/knowledge-base.md and MemPalace
  found: neither exists or is available; SBFL skipped (no failing test, iOS tests cannot run on Linux)
  implication: no known pattern to reuse
- timestamp: 2026-12-24
  checked: Birdi/Views/Bedside/BedsideView.swift:78-80
  found: .statusBarHidden(true), .persistentSystemOverlays(.hidden), .defersSystemGestures(on: .bottom); presented for the whole session by BedsideCover's fullScreenCover
  implication: the app hides both pieces of system chrome for as long as Bedside Mode is on; Alarms Home hides neither
- timestamp: 2026-12-24
  checked: Apple documentation for persistentSystemOverlays(_:) and prefersHomeIndicatorAutoHidden
  found: on iPhone, persistentSystemOverlays(.hidden) affects the Home indicator; the docs say nothing about the Dynamic Island
  implication: the modifier is a home-indicator-hiding preference; any island effect is undocumented behavior
- timestamp: 2026-12-24
  checked: https://github.com/readest/readest/issues/7471 and /pull/7717; search summaries of developer.apple.com/forums threads 717795 and 718088
  found: reports that hiding the home indicator blanks the Dynamic Island, Live Activities included. PR 7717 states that either the status bar or the home indicator hidden is enough (checked via SpringBoard "system chrome suppression" log in the iOS 27 simulator, not on a real island iPhone; its table does not show a status-bar-only case). Forum pages could not be fetched directly (bot check)
  implication: third-party evidence, consistent with the symptom; the status-bar-only claim is the weakest part
- timestamp: 2026-12-24
  checked: AudioEngine.swift and PreAlarmAudioController
  found: the .playAndRecord session is configured and activated only once the sunrise window opens (start(now:)); a call interrupts it. UAT note says the sound resumed after hanging up, so the session existed during that call
  implication: audio is not ruled out by the UAT run alone, but the category has no known effect on island activities; a call or timer outside the window separates the two
- timestamp: 2026-12-24
  checked: ActiveAlarmView.swift:80 and PreviewsAndTestsView.swift:59-79
  found: the Active Alarm preview hides only the status bar, not the home indicator
  implication: build 10 already contains a way to test the two modifiers separately
- timestamp: 2026-12-24
  checked: 02-UI-SPEC.md:172
  found: "Status bar hidden, home indicator hidden, bottom-edge system gesture deferred"
  implication: the code does what the spec asks; showing the call in the island is a design change, not only a code correction

## Resolution

root_cause: (probable, not device-confirmed) BedsideView.swift hides the home indicator (line 79, persistentSystemOverlays(.hidden)) and the status bar (line 78, statusBarHidden(true)) for the whole session; iOS blanks the Dynamic Island's activities, the call included, while the foreground app does that. Either modifier alone is reported to be enough.
fix: not applied (find_root_cause_only)
verification: |
  Cheapest device check on build 10, no new build, about a minute:
  1. Start a Clock timer, open Birdi on Alarms Home: the timer should show in the island (baseline).
  2. Tap Start Bedside Mode before the sunrise window: a blank island confirms the Bedside screen is the cause and rules out the audio session.
  3. Exit, open Settings, Diagnostics, Previews and tests, Show the Active Alarm screen (status bar hidden only): blank means the status bar alone suppresses it; timer still shown means only the home indicator modifier matters.
  A real call can replace the timer as a final confirmation.
files_changed: []

## Notes for the fix

- AND-gate: yes, the app hiding chrome (code) plus the iOS suppression rule (environment). Within the code, the two modifiers are reportedly each sufficient, so changing one alone may not help.
- Candidate causes considered: code (the two modifiers, audio session), environment (iOS chrome suppression), data (whether the pre-alarm window was open).
- Options: accept and reword the truth; or show the status bar and home indicator only while a call is active. The second needs an observable call flag (CallObserving is only polled today, for example from BedsideSession.tick()) and a UI-SPEC update.
- Why not caught: UI-SPEC and plan 02-01 require both modifiers; system chrome cannot be asserted in unit tests, and 02-RESEARCH assumption A6 left their behavior to a device check that did not cover the island.

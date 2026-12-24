---
status: diagnosed
trigger: "active-alarm-view-missing-under-sheets. The Active Alarm view appears when an alarm rings while the alarm editor or Settings sheet is up."
created: 2026-12-24T22:31:00Z
updated: 2026-12-24T22:31:00Z
---

## Current Focus

hypothesis: Confirmed from code, the device report and the platform rule. The Active Alarm is a fullScreenCover on the app root; the editor and Settings are sheets presented by the child AlarmsHomeView. The root cover cannot be presented while a sheet is up, and nothing closes the sheet or presents above it.
test: Done (code trace; differential against UAT tests 10 and 11). The SwiftUI presentation itself cannot be run on Linux.
expecting: n/a
next_action: Return diagnosis. Fix planning needs a choice between presenting above the sheet and closing the sheet.
bug_class: Bohrbug (seen with both sheets)
known_pattern_candidate: none (no knowledge-base.md; MemPalace not available)
candidate_causes:
  - "code: root fullScreenCover competes with a child's sheet for the one modal presentation (confirmed)"
  - "environment: iOS presents one modal at a time from a presentation context (the platform rule the code runs into; not run here)"
  - "code: ring detection or routing does not run while a sheet is up (eliminated)"
and_gate: "no. One design defect, shown by one trigger: any modal already on screen when the ring is detected."

## Symptoms

expected: The Active Alarm view appears.
actual: "active alarm screen did not show up in the alarm editor. the alarm screen did not show up in the settings."
errors: None reported
reproduction: Test 20 in UAT (TestFlight build 10). Open the alarm editor, then Settings, and let an alarm ring while each sheet is up.
started: Discovered during UAT

## Eliminated

- hypothesis: "Ring detection or routing does not run while a sheet is open, so route is never set."
  evidence: "The live-alarm loop is an unstructured Task in AlarmScheduler.startObserving (AlarmScheduler.swift:190-207), independent of which view is on screen. BedsideCoordinator.handleLive and showActiveAlarm read no sheet state (homeSheetIsOpen is used only by WakeUpPromptCoordinator). UAT tests 10 and 11 pass on the same path with no sheet."
  timestamp: 2026-12-24T22:31Z

## Evidence

- timestamp: 2026-12-24T22:31Z
  checked: every .sheet, .fullScreenCover, .alert, .confirmationDialog in Birdi/
  found: BirdiApp.swift:15-21 puts .wakeUpPromptCover and .bedsideCover on the NavigationStack. AlarmsHomeView.swift:61-71, a child, presents the editor and Settings as sheets. BedsideCover.swift:20-28 is a fullScreenCover whose item is non-nil whenever coordinator.route is non-nil.
  implication: The cover and the sheets are separate presentations. Being higher in the view tree does not put the cover above the sheet on screen.
- timestamp: 2026-12-24T22:31Z
  checked: BedsideCoordinator.swift:209-214, 273-342
  found: handleLive sets route = .activeAlarm regardless of sheets. setRoute only updates route and tells the prompt to wait. Nothing dismisses a sheet, and BedsideCoordinator has no sheet input.
  implication: The model says the Active Alarm is showing while the screen still shows the sheet.
- timestamp: 2026-12-24T22:31Z
  checked: WakeUpPromptCoordinator.swift:41-43, 82-85; AlarmsHomeView.swift:72-81; 01-18-PLAN.md:114
  found: The "Are you up?" cover, the same shape of root cover, is deliberately not presented while a Home sheet is open. The Bedside cover copied the shape without any sheet rule. 02-RESEARCH.md Pitfall 6 only covers the two covers against each other.
  implication: The sheet case was never designed for the Active Alarm.
- timestamp: 2026-12-24T22:31Z
  checked: 02-REVIEW.md WR-07, 02-REVIEW-DISPOSITION.md
  found: Code review predicted this before UAT ("A root fullScreenCover generally cannot present over a sheet shown by a child view"). Disposition is open.
  implication: Independent agreement with the mechanism.
- timestamp: 2026-12-24T22:31Z
  checked: BirdiTests/BedsideCoordinatorTests.swift:563-583
  found: Tests assert coordinator.route only; no test renders the cover or has a sheet up.
  implication: CI cannot see this failure.
- timestamp: 2026-12-24T22:31Z
  checked: web search (Apple Developer Forums 691423, 809343; reports mostly iOS 14-17)
  found: SwiftUI logs "Currently, only presenting a single sheet is supported. The next sheet will be presented when the currently presented sheet gets dismissed."
  implication: Matches the report. Not confirmed on iOS 27, and whether the cover appears after the sheet closes is unverified.
- timestamp: 2026-12-24T22:31Z
  checked: SBFL (Phase 1.25)
  found: Skipped. No failing test, and the app tests cannot run on Linux.
  implication: n/a

## Resolution

root_cause: |
  The Active Alarm view is presented by a fullScreenCover attached to the app root (BirdiApp.swift:21, BedsideCover.swift:20), while the alarm editor and Settings are sheets presented by the child AlarmsHomeView (AlarmsHomeView.swift:61-71). Only one of these can be on screen from that presentation chain, so with a sheet up the cover is not presented. BedsideCoordinator sets route = .activeAlarm with no knowledge of the sheet and does nothing to close it or to present above it.
fix: not applied (find_root_cause_only)
verification:
files_changed: []

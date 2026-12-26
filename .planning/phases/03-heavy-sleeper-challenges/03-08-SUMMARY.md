---
phase: 03-heavy-sleeper-challenges
plan: 08
subsystem: ios
tags: [swift, vision, imageio, avfoundation, camera, xctest]
requires:
  - phase: 03-02
    provides: "PhotoObjectCatalog, PhotoRules.captureDate"
provides:
  - "PhotoClassifying with VisionPhotoClassifier and FakePhotoClassifier"
  - "CameraProviding with CaptureCamera and FakeCamera, over a CameraHardware seam"
affects: [challenge-coordinator, photo-hunt, test-screen]
actuals:
  tokens: 7484
  tasks: 2
  commits: 4
commits: 4
plan_head_before: b127dd7026e3e2aceb51b9c0d7bec5ee747d0d1c
plan_head_after: 0f306e384807058df107a9295aa6eea543c50d3c
tech-stack:
  added: []
  patterns: ["Hardware calls behind a protocol, so the camera's timeout and drop rules are tested"]
key-files:
  created:
    - Birdi/Services/Challenges/PhotoClassifier.swift
    - Birdi/Services/Challenges/CameraSource.swift
    - BirdiTests/PhotoClassifierTests.swift
    - BirdiTests/CameraSourceTests.swift
  modified: []
key-decisions:
  - "03-08: CaptureCamera holds the rules and CaptureSessionHardware the AVCaptureSession"
requirements-completed: [HS-06, HS-07]
coverage:
  - id: D1
    description: "Catalog labels exist in Vision's identifiers"
    requirement: "HS-06"
    verification:
      - kind: unit
        ref: "BirdiTests/PhotoClassifierTests.swift#testEveryCatalogLabelIsOneTheClassifierKnows"
        status: pass
    human_judgment: false
  - id: D2
    description: "Labels and capture date from photo data, with nothing written"
    requirement: "HS-07"
    verification:
      - kind: unit
        ref: "BirdiTests/PhotoClassifierTests.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "Camera failure, timeout, light and late photo rules"
    requirement: "HS-06"
    verification:
      - kind: unit
        ref: "BirdiTests/CameraSourceTests.swift"
        status: pass
    human_judgment: true
    rationale: "The simulator has no camera; preview, rotation and capture are checked on the phone in plan 03-18"
duration: 18min
completed: 2026-12-26
status: complete
---

# Phase 3 Plan 08: Photo classifier and camera Summary

**Photo Hunt has a classifier that returns labels and the capture date, and a live camera that ends in a failed state instead of waiting.**

**The label test ran in the simulator and passed; it was not skipped.** Plan 03-15 does not have to show the label check for that reason.

## Task Commits

| Task | RED | GREEN |
|------|-----|-------|
| 1 Classifier | 6a62f34 | 937550e |
| 2 Camera | 63c31b5 | 0f306e3 |

## Verification

- ci-macos 51992005050 (RED 1): 482 app tests, 8 failures, all in `PhotoClassifierTests`.
- ci-macos 51993314168 (GREEN 1 and RED 2): 490 app tests, 16 failures, all in `CameraSourceTests`.
- ci-macos 51994433467 (GREEN 2): 490 app, 434 BirdiCore, 30 BirdiShared tests, 0 failures.
- `scripts/check_guards.sh`: guards OK. The grep criteria for file, library and log calls give 0.

## Deviations from Plan

**1. [Choice]** `CameraHardware` and `CameraError` are not named in the plan. They let the 5 second limit, the late photo and the interruption be tested.

## Self-Check: PASSED

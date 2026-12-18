---
phase: 01-core-alarm-engine-local-data
plan: 08
subsystem: infra
tags: [github-actions, testflight, xcodebuild, app-store-connect, signing, app-icon]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "Identity.xcconfig, ci-verify.sh and pinned checkout (01-05); project.yml and ci-macos.yml (01-06)"
provides:
  - "deploy.yml: signed Release archive uploaded to TestFlight on push to main and workflow_dispatch, build number = run number"
  - "scripts/ExportOptions.plist for app-store-connect upload with automatic signing"
  - "Interim 1024 x 1024 opaque app icon and generator script"
  - "Registered App IDs, App Store Connect app record 'Birdi Sleep', three ASC GitHub secrets (Admin Team key)"
  - "TestFlight build 2 (0.1) installed on the user's iPhone"
affects: [01-09, 01-16]

estimate:
  tokens: 40000
actuals:
  tokens: 6000
  tasks: 3
  commits: 1
plan_head_before: 312b00467cc795039331695cc3748169f4ddbbdf
plan_head_after: ab7a5804d222b76f3334a44a00d0be37bf79858a

tech-stack:
  added: [xcodebuild-exportArchive-upload]
  patterns:
    - "API key lives on the runner only as a chmod 600 file under $RUNNER_TEMP and is removed by an if: always() step"
    - "Secrets reach commands only through env:, never inline in run: text"
    - "Build number comes only from github.run_number; keep the file name deploy.yml so numbering never restarts"

key-files:
  created:
    - .github/workflows/deploy.yml
    - scripts/ExportOptions.plist
    - scripts/generate_app_icon.py
    - Birdi/Resources/Assets.xcassets/Contents.json
    - Birdi/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json
    - Birdi/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
  modified:
    - project.yml

key-decisions:
  - "App Store Connect record name is 'Birdi Sleep' (not 'Birdi'); bundle IDs are unaffected and the store name can change later"
  - "The Team API key was escalated from App Manager to Admin after the first export failed with a cloud signing permission error (plan T-01-16 rule); user approved and revoked the old key"
  - "Re-ran the deploy with workflow_dispatch instead of a new commit, so run number 2 produced build 2"

patterns-established:
  - "Deploy retries use gh workflow run deploy.yml --ref main; no empty commits"

requirements-completed: [FND-05, FND-06]

coverage:
  - id: D1
    description: "App IDs registered, app record 'Birdi Sleep' created, and ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY set as GitHub secrets"
    requirement: FND-05
    verification:
      - kind: other
        ref: "gh secret list shows the three names (user-performed in Apple and GitHub consoles)"
        status: pass
    human_judgment: false
  - id: D2
    description: "deploy.yml archives a signed Release build and uploads it to TestFlight with CFBundleVersion equal to the run number; run 50264483997 succeeded with CFBundleVersion 2"
    requirement: FND-06
    verification:
      - kind: integration
        ref: "gh run view 50264483997 (deploy.yml, all steps success; log prints CFBundleVersion: 2, CFBundleShortVersionString: 0.1)"
        status: pass
    human_judgment: false
  - id: D3
    description: "deploy.yml has no pull-request trigger, one non-cancelling concurrency group, an always() key removal step and passes the key only through env"
    requirement: FND-06
    verification:
      - kind: other
        ref: "grep acceptance criteria in 01-08-PLAN.md Task 2 (0 pull_request lines outside comments; cancel-in-progress: false, if: always(), secrets.ASC_PRIVATE_KEY each present)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Interim app icon is 1024 x 1024, 8-bit RGB, no alpha, and the archive's asset catalog compiled with --app-icon AppIcon"
    requirement: FND-06
    verification:
      - kind: other
        ref: "python3 struct check on AppIcon-1024.png (1024, 1024, 8, color type 2); actool line in run 50264483997 archive log"
        status: pass
    human_judgment: false
  - id: D5
    description: "The uploaded build installs and opens on the user's iPhone through TestFlight"
    requirement: FND-06
    verification: []
    human_judgment: true
    rationale: "Device install is a human action; the user reported 'installed build 2', matching CFBundleVersion 2 from the deploy log"

duration: about 30min including two deploy runs and one user checkpoint for the Admin key
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 08: TestFlight Deploy Pipeline Summary

**Pushes to main now produce a signed Release archive uploaded to TestFlight with the GitHub run number as build number, and build 2 of the early app shell ("Birdi Sleep" record) is installed on the user's iPhone.**

## Performance

- **Duration:** about 30 min of executor time plus the user's account steps
- **Completed:** 2026-12-18
- **Tasks:** 3 (Task 1 and Task 3 are user actions, Task 2 is the tracer)
- **Files:** 6 created, 1 modified
- **Commits:** 1 production commit (measured from the ledger)

## Recorded values

| Item | Value |
| ---- | ----- |
| App Store Connect app name | Birdi Sleep |
| App / widget / watch bundle IDs | org.kapadia.birdi, org.kapadia.birdi.widgets, org.kapadia.birdi.watchkitapp |
| Team ID | 2H4UTGBF2M |
| Production commit | ab7a580 |
| First deploy run | 50263265465, run number 1, failure at export (cloud signing permission error) |
| Successful deploy run | 50264483997, run number 2 (workflow_dispatch on main at ab7a580) |
| Uploaded build | CFBundleVersion 2, CFBundleShortVersionString 0.1 |
| Installed on device | build 2, reported by the user |

## Accomplishments

- `deploy.yml` (job `testflight` on `macos-26`, concurrency group `deploy-testflight`, cancel-in-progress false, `permissions: contents: read`) generates the project, writes the key, archives with `-allowProvisioningUpdates` and the Team API key, checks that CFBundleVersion equals the run number, then exports with `destination: upload`.
- `scripts/ExportOptions.plist`: `app-store-connect`, `upload`, team 2H4UTGBF2M, automatic signing, `manageAppVersionAndBuildNumber` false so the run number is kept.
- Interim opaque dawn-gradient icon generated with the Python standard library only, plus iPad orientation keys and `TARGETED_DEVICE_FAMILY "1,2"` in `project.yml`; upload validation accepted the build.
- The user confirmed the TestFlight install of build 2 on the iPhone. This first build is the plan 01-06 app shell, which is expected to show only "Birdi". Alarm features arrive in later builds.

## Task Commits

1. **Task 1: Apple App IDs, app record, API key, GitHub secrets** - user action, no commit
2. **Task 2: Tracer, signed upload to TestFlight** - `ab7a580` (feat)
3. **Task 3: Install on the iPhone** - user action, no commit

**Plan metadata:** recorded in the docs(01-08) commit that follows this file.

## Deviations from Plan

### Approved by the user

**1. [Account] App record named "Birdi Sleep" instead of "Birdi"**
- **Found during:** Task 1
- **Issue:** The plan suggests the name Birdi with a fallback.
- **Fix:** The user created the record as "Birdi Sleep". The bundle ID is unchanged and the store name can change later.

**2. [Security role] Team API key escalated from App Manager to Admin**
- **Found during:** Task 2, run 50263265465
- **Issue:** The App Manager key archived successfully but export failed with `Cloud signing permission error` and `No profiles for 'org.kapadia.birdi' / 'org.kapadia.birdi.widgets' were found`. This is the plan's listed signal that the key needs Admin (T-01-16).
- **Fix:** Stopped and returned a checkpoint. The user created an Admin Team key, reset the three secrets from their own terminal and revoked the old key. The deploy was re-run with `gh workflow run deploy.yml --ref main` (no new commit) and passed.
- **Verification:** Run 50264483997, all steps success.

**Total deviations:** 2 user-approved, 0 auto-fixed
**Impact on plan:** None on scope. One extra deploy run, so the first uploaded build is number 2, not 1. Build 1 was never uploaded.

## Authentication Gates

Task 1 (Apple consoles and secrets) and the Admin key reset were handled as human-action checkpoints, as normal flow.

## Security

- No key material was committed, printed, downloaded or stored by the agent. Logs show only masked values.
- The key file exists on the runner only under `$RUNNER_TEMP` with mode 600 and is deleted by the `if: always()` step, which succeeded in both runs.
- deploy.yml has no pull-request trigger of any kind (T-01-14).
- The old App Manager key was revoked by the user. The current key is Admin, so it should be revoked or downgraded in App Store Connect if a narrower role becomes sufficient.

## Known Stubs

None added by this plan. The icon is an intentional interim asset; the mascot art arrives in Phase 6.

## Issues Encountered

- Run number 1 failed at export (above). No other issues.
- Not verified from this Linux machine: anything beyond the CI logs and the user's report. Whether the app shell opened without closing was not separately reported; the user's message was "installed build 2".

## Next Phase Readiness

Every push to main uploads a new build. Plan 01-16 uses this pipeline to install the complete Phase 1 app for the device spike.

## Self-Check: PASSED

All created files exist and commit ab7a580 is an ancestor of HEAD (checked after writing this file).

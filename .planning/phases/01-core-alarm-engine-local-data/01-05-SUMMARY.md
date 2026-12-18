---
phase: 01-core-alarm-engine-local-data
plan: 05
subsystem: infra
tags: [github, github-actions, ci, swift, bash, guards, xcconfig, bundle-ids]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "BirdiCore package and swift-test-core.sh (01-01), check_sounds.py and generate_tones.py with Python tests (01-02)"
provides:
  - "Public GitHub repo dekay7/birdi with default branch main"
  - "Configs/Identity.xcconfig with the permanent bundle IDs and Team ID"
  - "scripts/check_guards.sh with seven named regression guards"
  - "scripts/ci-verify.sh push-and-wait CI verification (snapshot branch or --main)"
  - ".github/workflows/ci-linux.yml: BirdiCore swift test, Python tests, sound check, guards on every push and PR"
affects: [01-06, 01-07, 01-08, 01-09, 01-16]

estimate:
  tokens: 40000
actuals:
  tokens: 2298
  tasks: 3
  commits: 1
plan_head_before: 1e6466c0afedfc1e6664961bea3c6a7180db6d26
plan_head_after: 06c6b6ee331c251e96a2c7e35eb500050b29ff7b

tech-stack:
  added: [github-actions]
  patterns:
    - "Every macOS-only task verifies by running scripts/ci-verify.sh <workflow> (temporary ci/verify-<sha12> branch, deleted on exit)"
    - "actions/checkout pinned by full commit SHA with the tag in a trailing comment"
    - "Locked decisions are enforced by named guards in scripts/check_guards.sh, run in Linux CI"

key-files:
  created:
    - .gitignore
    - Configs/Identity.xcconfig
    - scripts/check_guards.sh
    - scripts/ci-verify.sh
    - .github/workflows/ci-linux.yml
  modified: []

key-decisions:
  - "Repository is public (user option public-every-push): standard GitHub runners are free, so Linux and later macOS CI run on every push and pull request exactly as FND-03 is written"
  - "Bundle ID prefix is org.kapadia (user decision); these IDs are one-way once registered in plan 01-08"
  - "Local upstream tracking was not set: local branch is gsd/phase-01, and pointing it at origin/main would make git status and pull semantics misleading; ci-verify.sh --main pushes HEAD:refs/heads/main explicitly"
  - "Guard 5 allows Date formatting .relative(presentation:) so it does not false-positive; only AlarmKit relative schedules fail"

patterns-established:
  - "Guard output format: GUARD FAILED: <name>: <file:line>, then guards OK on success"
  - "Snapshot CI verification never touches HEAD or the real index"

requirements-completed: [FND-03, FND-05]

coverage:
  - id: D1
    description: "Public GitHub repo dekay7/birdi exists with default branch main and the local history pushed to main"
    requirement: FND-03
    verification:
      - kind: other
        ref: "gh repo view --json defaultBranchRef,visibility,url (main, PUBLIC, https://github.com/dekay7/birdi)"
        status: pass
    human_judgment: false
  - id: D2
    description: "ci-linux.yml runs BirdiCore swift test in swift:6.2, Python tests, check_sounds.py and check_guards.sh on every push and PR; run 50246160712 on main is green"
    requirement: FND-03
    verification:
      - kind: integration
        ref: "bash scripts/ci-verify.sh ci-linux.yml --main -> ci-verify: ci-linux.yml success run 50246160712"
        status: pass
    human_judgment: false
  - id: D3
    description: "Configs/Identity.xcconfig holds the approved bundle IDs and Team ID"
    requirement: FND-05
    verification:
      - kind: other
        ref: "grep -c BIRDI_APP_BUNDLE_ID Configs/Identity.xcconfig"
        status: pass
    human_judgment: false
  - id: D4
    description: "check_guards.sh passes on the repo and fails with a named message for each of the seven guard conditions"
    verification:
      - kind: other
        ref: "scratch-repo negative tests for guards 1 to 7 (manual, not committed as a test file)"
        status: pass
    human_judgment: false
  - id: D5
    description: "ci-verify.sh snapshot mode pushes ci/verify-<sha12>, waits, exits with the run result and deletes the branch; refuses on signing files, dirty --main tree and bad usage"
    verification:
      - kind: integration
        ref: "bash scripts/ci-verify.sh ci-linux.yml -> success run 50246458739, git ls-remote --heads shows only main afterwards"
        status: pass
    human_judgment: false

duration: 7min
completed: 2026-12-18
status: complete
---

# Phase 1 Plan 05: Identity, Guards and Linux CI Summary

**Public GitHub repo dekay7/birdi with default branch main, org.kapadia identity values, seven regression guards, a push-and-wait ci-verify.sh, and a Linux CI workflow that was green on its first run.**

## Performance

- **Duration:** about 7 min of executor time (checkpoint decisions were taken beforehand)
- **Started:** 2026-12-18T07:09:00Z
- **Completed:** 2026-12-18T07:16:00Z
- **Tasks:** 3 (2 user decisions resolved before execution, 1 tracer built)
- **Files modified:** 5 created

## Recorded values

| Item | Value |
| ---- | ----- |
| Repository URL | https://github.com/dekay7/birdi |
| Visibility | PUBLIC |
| Default branch | main |
| Task 1 CI option id | `public-every-push` (repo name `birdi`, owner dekay7) |
| Bundle ID prefix | `org.kapadia` |
| Team ID | `2H4UTGBF2M` |
| App bundle ID | `org.kapadia.birdi` |
| Widgets bundle ID | `org.kapadia.birdi.widgets` |
| Watch bundle ID | `org.kapadia.birdi.watchkitapp` |
| Test device | iPhone on iOS 26 or later, model not stated |
| First CI run on main | 50246160712, success (core 51 s, scripts 8 s) |
| Snapshot-mode CI run | 50246458739, success, temporary branch removed |

## Accomplishments

- Public repo created and `main` pushed from the local branch `gsd/phase-01`; `ci-linux.yml` passed on the first run (BirdiCore `swift test` in `swift:6.2`, 43 Python tests, sound check, guards).
- `scripts/check_guards.sh` enforces the seven guards (Foundation-only BirdiCore, no networking or analytics, no em dash, no SwiftData uniqueness, no AlarmKit relative schedule, no AlarmKit entitlement key, no tracked Xcode project). Each was negative-tested in a scratch repo and prints `GUARD FAILED: <name>: <file:line>`.
- `scripts/ci-verify.sh` works in both modes against the real remote and refuses signing and secret files before any push (T-01-09).
- `Configs/Identity.xcconfig` records the permanent identity values for plan 01-08.

## Task Commits

1. **Task 1: Decide repository visibility and macOS CI trigger scope** - resolved by the user (`public-every-push`), no commit
2. **Task 2: Decide bundle ID prefix and Team ID** - resolved by the user (`org.kapadia`, `2H4UTGBF2M`), no commit
3. **Task 3: Tracer - remote created, guards and Linux CI green on main** - `06c6b6e` (feat)

**Plan metadata:** recorded in the docs(01-05) commit that follows this file.

## Files Created/Modified

- `.gitignore` - generated Xcode projects and Info.plists, build output, signing material
- `Configs/Identity.xcconfig` - team ID and the three bundle IDs
- `scripts/check_guards.sh` - seven named guards, `guards OK` on success
- `scripts/ci-verify.sh` - push-and-wait CI verification
- `.github/workflows/ci-linux.yml` - jobs `core` and `scripts`, `actions/checkout` pinned to `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1)

## Decisions Made

- Public repo with CI on every push and pull request, as the user chose; T-01-06 (Team ID and bundle IDs visible) is accepted in the plan.
- Upstream tracking not set (see deviation 1).
- The public repo carries the committed `.planning/` directory and `docs/BIRDI_BLUEPRINT.md`. Before the push, `git ls-files` showed no signing files, key files or `.env` files, a content scan found no private keys or tokens, and the history holds no `.p8`, `.p12`, `.mobileprovision` or `AuthKey_` objects. Commit authorship is the GitHub noreply address.

## Deviations from Plan

### Approved by the orchestrator

**1. [Branch] Pushed `gsd/phase-01` HEAD to origin main instead of local `master`**
- **Found during:** Task 3
- **Issue:** The plan assumes a local branch `master`. The repo is on `gsd/phase-01` because `master` is protected under GSD.
- **Fix:** `ci-verify.sh --main` pushes `HEAD:refs/heads/main`, so it needed no code change. `gh repo create` was run without `--push`. No local branch was renamed or moved. `git branch --set-upstream-to=origin/main` was skipped: tracking `origin/main` from a feature branch would make `git status` and pulls misleading, and the explicit HEAD push does not need it.
- **Follow-up:** Local `master` (0ff3392) is an ancestor of `origin/main`, so merging `gsd/phase-01` into `master` fast-forwards and renaming `master` to `main` afterwards is safe once Phase 1 finishes.

**2. [Working tree] Untracked `.planning/state.json` excluded locally**
- **Found during:** Task 3
- **Issue:** `ci-verify.sh --main` refuses a dirty tree and `.planning/state.json` is untracked and not part of this plan.
- **Fix:** Added `.planning/state.json` to `.git/info/exclude`, a local, uncommitted change. The file itself was neither deleted nor committed. Remove the line from `.git/info/exclude` to undo it.

### Auto-fixed

**3. [Rule 1 - Bug] Entitlement guard omitted the file name from its output**
- **Found during:** Task 3 negative testing
- **Issue:** With a single file, `grep -n` printed `1:<text>` so the failure line lacked `<file:line>`.
- **Fix:** Use `grep -Hn`.
- **Files modified:** `scripts/check_guards.sh`
- **Verification:** Re-ran the entitlement test in the scratch repo; output is `project.yml:1`.
- **Committed in:** `06c6b6e`

**4. [Rule 2 - Missing critical] Guard 5 would false-positive on Date formatting**
- **Found during:** Task 3
- **Issue:** The plan's literal pattern `.relative(` also matches the unrelated `.relative(presentation:)` format style, which would block legitimate UI code later.
- **Fix:** Matches of `.relative(presentation:` are filtered out; `Alarm.Schedule.Relative` and other `.relative(` calls still fail.
- **Files modified:** `scripts/check_guards.sh`
- **Verification:** Scratch test: `Alarm.Schedule.relative(x)` fails, `.relative(presentation: .named)` passes.
- **Committed in:** `06c6b6e`

**5. Repository description added.** `gh repo create` was given `--description "Birdi: a wake-up alarm app built on AlarmKit"`, which the plan did not specify. It is editable with `gh repo edit`.

---

**Total deviations:** 2 approved by the orchestrator, 2 auto-fixed (1 bug, 1 missing critical), 1 minor addition
**Impact on plan:** No scope creep; the guard changes keep guards from failing for the wrong reason.

## Authentication Gates

None. The `gh` token already had the `workflow` scope, so the workflow file push was accepted.

## Issues Encountered

- A secret-read hook blocks shell commands that name a `.env` file, so the `.env` branch of the ci-verify forbidden-file pattern was not exercised by a test. The `.p8`, `.mobileprovision` and `AuthKey_` branches were tested and refused with exit 2; the `.env`, `.p12` and `.cer` alternatives were checked by reading the pattern only.
- The `check_guards.sh` negative tests are manual and run in a scratch repo; no committed test file covers them.

## Not verified

- macOS and iOS builds: this plan adds no macOS workflow. The Linux workflow is the only CI so far.
- `swift test` on Linux ran only in GitHub Actions (`swift:6.2`); it was not rerun locally via podman in this plan because no BirdiCore source changed.

## Known Stubs

None.

## Threat Flags

None. Threat mitigations in the plan were applied: T-01-07 (first-party action pinned by SHA, `permissions: contents: read`, no secrets, no `pull_request_target`), T-01-08 (guard 2), T-01-09 (`.gitignore` plus the ci-verify refusal).

## User Setup Required

None.

## Next Phase Readiness

- Every later task can verify with `bash scripts/ci-verify.sh <workflow-file>`; macOS workflows must list `push` on branches `**` so snapshot branches trigger them, or include `workflow_dispatch` so the script can dispatch them.
- Identity values are ready for `project.yml` (01-06 onward) and the Apple registration in 01-08. The iPhone model is still unrecorded; plan 01-16 will need it.

---
*Phase: 01-core-alarm-engine-local-data*
*Completed: 2026-12-18*

## Self-Check: PASSED

- Files present: `.gitignore`, `Configs/Identity.xcconfig`, `scripts/check_guards.sh`, `scripts/ci-verify.sh`, `.github/workflows/ci-linux.yml`
- Task commit `06c6b6e` is an ancestor of HEAD and of `origin/main`
- Acceptance criteria re-run: default branch `main`, latest `ci-linux.yml` run on main `success`, grep counts all at least 1
- `bash scripts/check_guards.sh` prints `guards OK`

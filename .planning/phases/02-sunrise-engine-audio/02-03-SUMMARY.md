---
phase: 02-sunrise-engine-audio
plan: 03
subsystem: audio-pipeline
tags: [ffmpeg, ffprobe, aac, caf, mp4, freesound, cc0, alarmkit]

requires:
  - phase: 01-core-alarm-engine-local-data
    provides: "check_sounds.py manifest checker, generate_tones.py caf_bytes, 01-SPIKE tone length findings"
provides:
  - "scripts/make_sounds.py loop subcommand: one downloaded recording becomes a crossfaded, loudness-matched 60 to 180 second AAC .m4a"
  - "scripts/check_sounds.py per-kind rules: tones must be LPCM .caf of 25 s or less, loops must be .m4a of 60 to 180 s, fail closed"
  - "02-SOUNDS.md with the shortlist and the user's recorded choices (5 loops with start times, 2 kept tones, 3 sounds dropped)"
affects: [02-06-real-sounds, sound-catalog, acknowledgements]

actuals:
  tokens: 12400
  tasks: 3
  commits: 4

plan_head_before: 8fcf0c5ce8b4b17cf0d5834a7a3408aed64cb748
plan_head_after: 1f33088c35baf435981fd78cf91edbf27b9081fd

tech-stack:
  added: []
  patterns:
    - "Downloaded originals are untrusted: ffprobe allow-list and audio-stream check before any decode, ffmpeg run with argument lists"
    - "Checker reads CAF and MP4 headers itself (stdlib only) and treats an unreadable header as a violation"

key-files:
  created:
    - scripts/make_sounds.py
    - scripts/test_make_sounds.py
    - .planning/phases/02-sunrise-engine-audio/02-SOUNDS.md
  modified:
    - scripts/check_sounds.py
    - scripts/test_check_sounds.py

key-decisions:
  - "User dropped light_wind, bright_birdsong and rising_tone entirely; the shipped set becomes 5 loops and 2 tones (crisp_chime, soft_bell)"
  - "Loop start times chosen from loudness and transient analysis (steadiest 94 s window), not by ear"
  - "Originals stay in the untracked, git-excluded audio-final/ folder and are never copied into the repo"

patterns-established:
  - "Per-kind manifest rules in check_entry: tone = .caf and at most 25 s, loop = .m4a and 60 to 180 s"

requirements-completed: []

duration: "2 days wall clock (two executor sessions; most of it waiting on the listening checkpoint)"
completed: 2026-12-22
status: complete
---

# Phase 2 Plan 03: Sound Pipeline and Listening Choices Summary

**Seamless-loop maker (ffmpeg crossfade plus static loudness gain, AAC .m4a) and a fail-closed per-kind sound checker, with the user's real picks for 5 CC0 loops recorded and 3 sounds dropped.**

## Performance

- **Duration:** about 2 days wall clock, dominated by the human listening checkpoint
- **Started:** 2026-12-20T11:2xZ (first executor session)
- **Completed:** 2026-12-22
- **Tasks:** 3 of 3
- **Files modified:** 5 (3 created, 2 modified)

## Accomplishments

- `make_sounds.py loop` turns a source file into `<id>.m4a` with a crossfaded loop point and one static gain toward -20 LUFS. It probes the input first (container allow-list, audio stream required, long enough for start + length + crossfade) and checks its own output length.
- `check_sounds.py` now reads CAF and MP4 headers with the standard library only. It rejects tones over 25 s, loops outside 60 to 180 s, wrong extensions and cut-off headers. Spike files keep their old rules.
- 84 tests pass on the dev box (49 checker tests, 11 loop-maker tests among them); `python3 scripts/check_sounds.py` prints `sounds.json OK: 8 sounds`.
- 02-SOUNDS.md holds the license-checked shortlist and the final choices. The five chosen pages were re-read on 2026-12-22 and all show the CC0 1.0 deed. `ffprobe` read all five originals as stereo audio, each long enough for its start + 90 s loop + 4 s crossfade.

## Chosen sounds

| id | source | start | original length |
|----|--------|-------|-----------------|
| gentle_birds | squashy555 573080, Dawn Chorus Birdsong | 418 s | 531.3 s |
| soft_rain | Garuda1982 757276, Gentle Rain on Leaves | 61 s | 1140.8 s |
| ocean_waves | SamsterBirdies 578524, Calm ocean waves | 6 s | 179.7 s |
| forest_stream | gluckose 333987, stream2.wav | 30 s | 156.0 s |
| morning_forest | Fester993 564436, Forest Ambience 1.wav | 8 s | 181.2 s |
| crisp_chime | keep generated tone | - | - |
| soft_bell | keep generated tone | - | - |
| light_wind, bright_birdsong, rising_tone | dropped by user | - | - |

`audio-final/179505__anemoneblondie__espring-country-lane-robin-song.wav` was a replacement offered for bright_birdsong. It is not chosen and unused.

## Task Commits

1. **Task 1 RED: failing tests for per-kind checks and loop maker** - `39b0648` (test)
2. **Task 1 GREEN: loop maker and per-kind sound checks** - `5fdeb7b` (feat)
3. **Task 2: sound shortlist and listening instructions** - `1c0cd27` (docs)
4. **Task 3: record user sound choices** - `1f33088` (docs)

**Plan metadata:** committed separately after this file (docs: complete plan).

## Files Created/Modified

- `scripts/make_sounds.py` - `probe_input`, `loop_filter_graph`, `loop` subcommand
- `scripts/test_make_sounds.py` - filter-graph substring tests and ffmpeg-gated end-to-end tests
- `scripts/check_sounds.py` - `caf_duration_seconds`, `mp4_duration_seconds`, per-kind rules
- `scripts/test_check_sounds.py` - real CAF and MP4 fixtures, per-kind tests
- `.planning/phases/02-sunrise-engine-audio/02-SOUNDS.md` - shortlist, listening steps, User choices

## Decisions Made

- The user dropped three sounds, so the product ships 5 loops and 2 tones. Both kept tones stay as generated CC0 audio (D-18), so no TestFlight ring test is needed for tone replacement.
- Start times came from loudness and transient analysis of each file (steadiest 94 s window). Nobody has listened to the resulting loops yet; the user may want to hear the five `.m4a` files once plan 02-06 builds them.

## Deviations from Plan

### Scope changes from the user (not auto-fix rules)

**1. User dropped light_wind, bright_birdsong and rising_tone**
- **Found during:** Task 3 (checkpoint response)
- **Effect:** The plan assumed 6 loops and 4 tones, so the Task 3 acceptance line "10 filled rows" is met as 10 rows, where 3 are marked "dropped by user" with no file, start or license.
- **Follow-up (not done in this plan, per instructions):** remove the three ids from `Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift`, `Birdi/Resources/Sounds/sounds.json`, their placeholder `.caf` files, the related tests, any picker UI copy that names six loops or four tones, the SND-01 wording in REQUIREMENTS.md and ROADMAP.md, and the scope of plan 02-06. The orchestrator is handling this.

**2. Downloads live in `audio-final/` inside the repo directory, not in a folder outside it**
- **Effect:** The plan said originals go outside the repo. The user placed them in `/home/darsh/Documents/birdi/audio-final/`, which is untracked and listed in `.git/info/exclude`, so `git status --porcelain` stays clean and nothing is staged. Files were not renamed to `<id>.<ext>`; the recorded paths use the original Freesound file names.

**3. License re-check done with curl, not a browser tool**
- The five source pages were fetched and the license link read (all `creativecommons.org/publicdomain/zero/1.0/`). This is a link match on the page, not a reading of the visible text.

**Total deviations:** 0 auto-fixed; 3 scope or process notes above.
**Impact on plan:** None on correctness. Plan 02-06 and the catalog must shrink to match the user's choices.

## Issues Encountered

None. The plan paused at the blocking checkpoint, and the user's response was applied as given.

## Known Stubs

None in the files this plan changed.

## Threat Flags

None. The plan's threat register (T-02-07 input handling, T-02-08 license recording, T-02-09 output path) is covered by the probe allow-list, the page re-check and the id pattern check. Originals are not committed.

## User Setup Required

None.

## Next Phase Readiness

- Plan 02-06 can run `make_sounds.py loop` for the five chosen files with the start times above (default 90 s length, 4 s crossfade), then write the manifest rows with license CC0-1.0 and the Freesound source URLs.
- SND-01 is not complete: the real loops and the catalog changes land in plan 02-06, so the requirement stays pending.
- Open question for the user: whether the 5 loops sound right once built (start times were picked by analysis, not by ear).

## Self-Check: PASSED

- Files found: scripts/make_sounds.py, scripts/test_make_sounds.py, scripts/check_sounds.py, scripts/test_check_sounds.py, 02-SOUNDS.md
- Commits found in history: 39b0648, 5fdeb7b, 1c0cd27, 1f33088
- `git status --porcelain` clean before this file; no audio file tracked outside Birdi/Resources/Sounds/

---
*Phase: 02-sunrise-engine-audio*
*Completed: 2026-12-22*

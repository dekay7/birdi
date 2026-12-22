---
phase: 02-sunrise-engine-audio
plan: 06
subsystem: audio-library
tags: [ffmpeg, aac, m4a, freesound, cc0, manifest, sound-checker]
requires:
  - phase: 02-sunrise-engine-audio
    provides: "02-03 loop maker (make_sounds.py loop), per-kind checker rules, the user's sound choices"
provides:
  - "Five seamless 90 s pre-alarm loops as .m4a in the app bundle, credited in sounds.json"
  - "Library cut to two kept tones (crisp_chime, soft_bell); the three dropped ids removed everywhere"
  - "check_sounds.py final library rule, on by default"
  - "A draft whose pre-alarm sound is no longer a loop validates to gentle_birds"
affects: [02-09-audio-engine, acknowledgements, sound-catalog]
requirements-completed: [SND-01]

actuals:
  tokens: 60000
  tasks: 3
  commits: 8

plan_head_before: 595868d3048778f2e731c85be8fea7e25200d579
plan_head_after: a52a8657320c8da5c2d07be6be6ab4e56cd98ff2

tech-stack:
  added: []
  patterns:
    - "Final library rule: FINAL_LOOP_IDS and FINAL_TONE_IDS checked only on the default run or with --require-final-library"
key-files:
  created:
    - Birdi/Resources/Sounds/gentle_birds.m4a
    - Birdi/Resources/Sounds/soft_rain.m4a
    - Birdi/Resources/Sounds/ocean_waves.m4a
    - Birdi/Resources/Sounds/forest_stream.m4a
    - Birdi/Resources/Sounds/morning_forest.m4a
  modified:
    - Birdi/Resources/Sounds/sounds.json
    - scripts/check_sounds.py
    - scripts/test_check_sounds.py
    - scripts/generate_tones.py
    - scripts/test_generate_tones.py
    - Packages/BirdiCore/Sources/BirdiCore/SoundCatalog.swift
    - Packages/BirdiCore/Sources/BirdiCore/AlarmDraft.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/SoundCatalogTests.swift
    - Packages/BirdiCore/Tests/BirdiCoreTests/AlarmDraftTests.swift
    - BirdiTests/AppBundleTests.swift
    - BirdiTests/AcknowledgementsTests.swift
    - BirdiTests/AlarmKitLabTests.swift
    - BirdiTests/AppServicesTests.swift
    - docs/BIRDI_BLUEPRINT.md
    - .planning/phases/02-sunrise-engine-audio/02-SOUNDS.md
  deleted:
    - Birdi/Resources/Sounds/bright_birdsong.caf
    - Birdi/Resources/Sounds/rising_tone.caf
key-decisions:
  - "No tone is replaced, so the planned make_sounds.py tone subcommand and make_tone were not built (user decision override)"
  - "morning_forest built at -24.5 LUFS instead of -20: its source is about 30 dB quieter than the others"
  - "Stored alarms: a tone id the manifest no longer lists keeps the Phase 1 fallback (system sound, tested); an unknown pre-alarm loop id now validates to gentle_birds"
status: complete
completed: 2026-12-22
---

# Phase 2 Plan 06: Real Sounds Summary

**Five seamless 90 s CC0 loops built from the user's recordings and shipped with full credits, the library cut to the two kept tones, and a checker that refuses an incomplete library by default.**

## Accomplishments

- `make_sounds.py loop` built gentle_birds, soft_rain, ocean_waves, forest_stream and morning_forest from `audio-final/` at the user's start times (90 s, 4 s crossfade). Each file is 90.00 s; a decode check put the first and last 200 ms within 1.6 dB of each other for all five (limit 3 dB). Processing table is in 02-SOUNDS.md.
- `sounds.json` now holds 2 tones, 5 loops (title, author, https source URL, CC0-1.0) and the 4 spike files. `python3 scripts/check_sounds.py` prints `sounds.json OK: 11 sounds`.
- `check_sounds.py`: `FINAL_LOOP_IDS`, `FINAL_TONE_IDS`, `final_library_violations`, `--require-final-library`. The rule is on when `--sounds-dir` is not given, so the CI call enforces it; `--sounds-dir` alone keeps the loose run.
- Dropped ids are gone: catalog, manifest, tone generator, tests, blueprint; `bright_birdsong.caf` and `rising_tone.caf` deleted. `grep light_wind|bright_birdsong|rising_tone|Light Wind` over Birdi/ BirdiTests/ Packages/ scripts/ gives 0 hits.
- Fallbacks for stored alarms: Phase 1 already rings an unknown tone id with the system sound (`testUnknownToneFallsBackToTheDefaultSound`). A pre-alarm loop id that is not a shipped loop had no handling, so `AlarmDraft.validated()` now maps it to gentle_birds (`nil`, meaning no sound, is kept). Two tests added.
- `AppBundleTests`: loop resolution test (manifest loops equal the picker's five ids in order, each .m4a resolves in the bundle); tone count is 2.

## Task Commits

1. Task 1 RED: `69788cf` (test) loop resolves in bundle
2. Task 1 GREEN: `dd4449c` (feat) gentle_birds loop shipped
3. Task 2 RED: `235db1d` (test) five-loop, two-tone library
4. Task 2 GREEN: `ad86877` (feat) dropped ids removed; `a1e6d09` (docs) blueprint counts
5. Task 3 RED: `1051cb7` (test) final library rule
6. Task 3 GREEN: `3c21d2b` (feat) four loops and the rule
7. Fix: `a52a865` (test) two app tests still counted four tones

Final macOS CI snapshot run (`ci-verify.sh ci-macos.yml`) succeeded on the last commit: run 51012766478. The tracer run after Task 1 also succeeded (run 50998096941).

## Deviations from Plan

**1. [User decision override] No tone subcommand.** No tone is replaced, so `make_tone` and `make_sounds.py tone` were skipped, along with the Task 2 acceptance line `grep -c "def make_tone"`. Task 2 became the removal of the three dropped sounds. Crossfade is the tool's 4 s default, not the plan's 2 s.

**2. [Rule 3 - Blocking] morning_forest refused at the default loudness.** The whole Fester993 recording sits near -60 dBFS (-54.2 LUFS at the chosen start), so reaching -20 LUFS needs +34 dB and the tool refuses above 30 dB. I kept the user's start (8 s) and built it with `--target-lufs -24.5` (gain +29.7 dB). It ships about 4.5 dB quieter than the other loops and its own noise floor is lifted by 30 dB. Fix and files: `3c21d2b`.

**3. [Rule 1 - Bug] Hard-coded counts.** `test_generate_tones.py` expected exactly 8 sounds, and `AlarmKitLabTests` and `AppServicesTests` expected 4 tones. The Python ones were fixed in `dd4449c`/`ad86877`. The two Swift ones only showed up in CI (first final run failed on them); fixed in `a52a865` and CI then passed.

**4. [Rule 2 - Missing] Blueprint copy** said 6 loops and 4 tones and listed the dropped ids; updated in `ad86877` and `a1e6d09`.

**5. Tracer gate.** The tracer's `<human-check>` (listening) is marked non-blocking and I cannot listen, so I re-ran its automated verify (checker plus CI) and continued.

**Total deviations:** 1 override, 3 auto-fixed, 1 gate note. **Impact:** none on scope; the listening risk below is new information.

## Needs a human ear (not blocking)

- Play each loop twice (`ffplay -nodisp -loop 0 Birdi/Resources/Sounds/<id>.m4a`) and listen for a click at the seam. Nobody has heard any of the five.
- morning_forest is the likely weak spot (see deviation 2). If it sounds like hiss, swap in vhio 789074 or xkeril 757868 from the shortlist. soft_rain and forest_stream also took +24 and +19 dB; soft_rain, ocean_waves and forest_stream decode to peaks of about 0 dBFS, so listen for crackle at high volume.
- A stored alarm with a dropped tone id (no such alarm should exist outside dev builds) rings with the system sound, not crisp_chime; its editor picker shows a row titled from the id.

## Known Stubs

None.

## Threat Flags

None. T-02-14 (tone length) and T-02-15 (completeness) are covered by the checker rules and the bundle test; T-02-16: credits copied from the pages re-checked at the 02-03 checkpoint. `audio-final/` was never staged.

## Self-Check: PASSED

- All five .m4a files exist and are tracked (`git ls-files Birdi/Resources/Sounds`); the two dropped .caf files are deleted.
- Commits found in history: 69788cf, dd4449c, 235db1d, ad86877, a1e6d09, 1051cb7, 3c21d2b, a52a865.
- `python3 scripts/check_sounds.py` OK, 97 script tests OK, BirdiCore 265 tests pass, macOS CI success.
- Acceptance counts: loop entries 5 (>=5), `def test` in test_check_sounds.py 62 (>=42), `require-final-library` in check_sounds.py 2, AppBundleTests tests 4, Processing present.

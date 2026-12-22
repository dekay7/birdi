# Phase 2 Sound Shortlist (SND-01, D-17, D-18)

This file is the working sheet for choosing Birdi's real sounds. Claude shortlisted candidates and read each license from the source page. You listen and choose. Nothing here is final until the "User choices" table at the bottom is filled in.

What I could and could not check:

- Checked on 2026-12-20 by opening each Freesound page: title, author, license line (the license link on the page), duration and sample rate. Only Creative Commons 0 (CC0-1.0), Attribution 4.0 (CC-BY-4.0) and Attribution 3.0 (CC-BY-3.0) are listed. Every other license, and anything unclear, was dropped (D-17: no NC, no ND, no share-alike).
- Not checked: how any of it sounds. I cannot listen. The "why it fits" lines come from the page description and tags, so treat them as a guess and trust your ears.
- Durations are the full recording. Each loop needs at least 70 seconds of steady audio, no sudden sounds, no voices, no music.

## Loops

Six pre-alarm loops. Pick one candidate per id. The loop tool turns the chosen part into a seamless 60 to 180 second `.m4a`.

### gentle_birds

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| Dawn Chorus Birdsong | squashy555 | https://freesound.org/people/squashy555/sounds/573080/ | CC0-1.0 | 8:51 | Robin, goldfinch and song thrush at 4 am; long steady chorus; the page lists no human noise. |
| Dawn chorus - Hampshire countryside Springtime | richwise | https://freesound.org/people/richwise/sounds/466242/ | CC0-1.0 | 9:53 | Dawn chorus before sunrise far from roads; the page mentions a couple of distant aircraft, so listen for those. |
| Bird ambience. Coniferous forest dawn chorus. | SamsterBirdies | https://freesound.org/people/SamsterBirdies/sounds/745273/ | CC0-1.0 | 9:49 | Dawn chorus beside a lake in a conifer forest, recorded with Primo EM272 microphones. |

### soft_rain

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| Gentle Rain on Leaves with Soft Wind and Suburban Ambience | Garuda1982 | https://freesound.org/people/Garuda1982/sounds/757276/ | CC0-1.0 | 19:01 | Very long, soft rain on leaves with light wind; pick a stretch without suburban noise. |
| gentle steady spring rain city | Garuda1982 | https://freesound.org/people/Garuda1982/sounds/852917/ | CC0-1.0 | 7:56 | Steady, even rain recorded at night in a city; should be easy to find a clean 70 seconds. |
| Gentle Rain from Window.wav | YostPeter | https://freesound.org/people/YostPeter/sounds/523405/ | CC0-1.0 | 2:14 | Soft rain patter from a window; the page says distant highway noise is occasionally audible. |

### ocean_waves

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| Ocean_coast_04_092025_0659AM | YevgVerh | https://freesound.org/people/YevgVerh/sounds/827530/ | CC0-1.0 | 3:01 | Light waves on a sand beach in the early morning. |
| Gentle waves at Priory Bay, Isle of Wight | richwise | https://freesound.org/people/richwise/sounds/848039/ | CC0-1.0 | 3:19 | Gentle waves with faint early birdsong; the page notes constant distant marine traffic, so check for hum. |
| Calm ocean waves | SamsterBirdies | https://freesound.org/people/SamsterBirdies/sounds/578524/ | CC0-1.0 | 3:00 | Calm waves with fizzing water; the author tags it as a loop. |

### forest_stream

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| stream2.wav | gluckose | https://freesound.org/people/gluckose/sounds/333987/ | CC0-1.0 | 2:36 | Small meandering woodland stream, stereo pair; tagged with early-spring birdsong. |
| Calm Stream In Forest.wav | BurghRecords | https://freesound.org/people/BurghRecords/sounds/578068/ | CC0-1.0 | 7:47 | Babbling stream in the Scottish Borders, tagged relaxing. |
| Stream Wyre forest 8.1.14.flac | turbostream | https://freesound.org/people/turbostream/sounds/220528/ | CC0-1.0 | 6:30 | Small woodland brook in the English Midlands; lossless FLAC. |

### morning_forest

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| Forest Ambience 1.wav | Fester993 | https://freesound.org/people/Fester993/sounds/564436/ | CC0-1.0 | 3:01 | Plain summer forest ambience in Italy, nothing else described. |
| AMBForst Small forest ambience with birds on a headland, Karlskrona, Sweden | vhio | https://freesound.org/people/vhio/sounds/789074/ | CC0-1.0 | 6:44 | Cold-morning forest with great tits, leaves and trees; crows and gulls are mixed in, and swans bark and flap near the end, so use an earlier start time. |
| Morning in swiss mountain | xkeril | https://freesound.org/people/xkeril/sounds/757868/ | CC0-1.0 | 1:58 | Quiet pre-sunrise mountain forest with wind, waking birds and a distant river; short, so the usable window is tight. |

### light_wind

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| forest_ambience_steady_breeze_summer_sweden_leaves_light_wind_distant_highway_loop_m10.wav | johanwestling | https://freesound.org/people/johanwestling/sounds/460178/ | CC0-1.0 | 1:43 | Steady breeze in leaves, already cut as a loop; the name says distant highway, so listen for a hum. |
| air tone cold constant light wind +distant winter village sounds Quaqtaq, Nunavik1.flac | kyles | https://freesound.org/people/kyles/sounds/450141/ | CC0-1.0 | 1:37 | Constant light wind tone; the title mentions faint distant village sounds. Short, so the start time must stay under about 20 seconds. |
| Ext, distance village, light wind in tree-01.wav | YevgVerh | https://freesound.org/people/YevgVerh/sounds/151151/ | CC-BY-4.0 | 1:58 | Light wind in a tree with a bird in the background and a far village; CC BY needs credit, which the Acknowledgements screen gives. |

## Tones

The four alarm tones are the sounds AlarmKit rings. Each must end up as a linear PCM `.caf` of at most 25 seconds (D-19), and every tone you replace needs a TestFlight ring test afterwards. Keeping a generated tone is fine (D-18); they stay CC0 and need no download.

First listen to the four generated tones from the repo root (`q` or Escape closes ffplay):

| Tone id | Current file | Listen with |
|---------|--------------|-------------|
| crisp_chime | Birdi/Resources/Sounds/crisp_chime.caf | `ffplay -nodisp -autoexit Birdi/Resources/Sounds/crisp_chime.caf` |
| bright_birdsong | Birdi/Resources/Sounds/bright_birdsong.caf | `ffplay -nodisp -autoexit Birdi/Resources/Sounds/bright_birdsong.caf` |
| soft_bell | Birdi/Resources/Sounds/soft_bell.caf | `ffplay -nodisp -autoexit Birdi/Resources/Sounds/soft_bell.caf` |
| rising_tone | Birdi/Resources/Sounds/rising_tone.caf | `ffplay -nodisp -autoexit Birdi/Resources/Sounds/rising_tone.caf` |

Then decide "keep" or pick a real recording for each id. Replacement candidates (each can be trimmed to 25 seconds or less):

### crisp_chime

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| ambientBell.wav | Divinux | https://freesound.org/people/Divinux/sounds/198416/ | CC0-1.0 | 0:20 | Very soft bell chime that fades out; calm, a little softer than "crisp". |
| Single Chime | steffcaffrey | https://freesound.org/people/steffcaffrey/sounds/449946/ | CC0-1.0 | 0:09 | One strike from metal garden chimes with a hard mallet; short, so it would be repeated to fill the ring. |

### bright_birdsong

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| Robin's spring song | itinerantmonk108 | https://freesound.org/people/itinerantmonk108/sounds/733104/ | CC0-1.0 | 0:25 | Robins singing in spring, phone recording; already under the 25 second limit, check background noise. |
| E.spring, country lane, robin song.wav | AnemoneBlondie | https://freesound.org/people/AnemoneBlondie/sounds/179505/ | CC0-1.0 | 0:36 | Robin song on an English lane with other birds; needs trimming to 25 seconds or less. |

### soft_bell

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| Bell rings timidly.wav | Fenodyrie | https://freesound.org/people/Fenodyrie/sounds/583947/ | CC0-1.0 | 0:11 | Small bronze bell rung softly three times. |
| Soft simple bell loop.mp3 | ZHRØ | https://freesound.org/people/ZHR%C3%98/sounds/620003/ | CC0-1.0 | 0:10 | Synthesized soft bell loop; MP3 source, so slightly lossy before it becomes PCM. |

### rising_tone

| Title | Author | Source URL | License | Duration | Why it fits |
|-------|--------|------------|---------|----------|-------------|
| Hand Bells, Chromatic, Ascending.wav | InspectorJ | https://freesound.org/people/InspectorJ/sounds/339823/ | CC-BY-4.0 | 0:16 | Thirteen hand-bell notes climbing from low C to high C; a literal rising tone. CC BY needs credit. |
| Synth Rise.wav | Creeper_Ciller78 | https://freesound.org/people/Creeper_Ciller78/sounds/346264/ | CC0-1.0 | 0:17 | A soft synth swell that grows over about 17 seconds. |

## How to choose

1. Open a candidate's page and press play on the page preview. The preview is only for listening; do not use it as the source file.
2. Loops: write one pick per loop id. Prefer a recording with no sudden sounds, voices, traffic or music for at least 70 seconds.
3. Tones: write "keep" or a candidate for each id.
4. Download each chosen original from its page while logged in to Freesound, into a folder outside this repo, for example `~/Downloads/birdi-sounds/`. Name each file `<id>.<original extension>`, for example `gentle_birds.wav` or `bright_birdsong.flac`.
5. Optional: note a start time in seconds for the best steady part (the loop tool starts at 0 by default).
6. Reply with your picks, the folder path and any start times. I fill in the table below, re-open each chosen page to confirm the license has not changed, and run `ffprobe` on every download. Originals are never copied into the repo.

## User choices

Filled in at the Task 3 checkpoint (2026-12-22). Originals sit in `audio-final/` at the repo root. That folder is untracked and listed in `.git/info/exclude`, so the originals are never staged or committed. "license re-checked" is the license read again from the Freesound page on 2026-12-22 (the page links the CC0 1.0 deed, creativecommons.org/publicdomain/zero/1.0/). Start times were chosen by analysing each file's loudness and transients for the steadiest 94 second window (90 second loop plus 4 second crossfade). `ffprobe` shows every file is long enough for start + 94 s.

| id | choice | file path | start | license re-checked |
|----|--------|-----------|-------|--------------------|
| gentle_birds | squashy555 573080 (Dawn Chorus Birdsong) | audio-final/573080__squashy555__dawn-chorus-birdsong.wav (531.3 s, 44.1 kHz stereo PCM16) | 418 s | CC0-1.0 |
| soft_rain | Garuda1982 757276 (Gentle Rain on Leaves with Soft Wind and Suburban Ambience) | audio-final/757276__garuda1982__gentle-rain-on-leaves-with-soft-wind-and-suburban-ambience.wav (1140.8 s, 48 kHz stereo PCM24) | 61 s | CC0-1.0 |
| ocean_waves | SamsterBirdies 578524 (Calm ocean waves) | audio-final/578524__samsterbirdies__calm-ocean-waves.flac (179.7 s, 48 kHz stereo FLAC) | 6 s | CC0-1.0 |
| forest_stream | gluckose 333987 (stream2.wav) | audio-final/333987__gluckose__stream2.wav (156.0 s, 44.1 kHz stereo PCM16) | 30 s | CC0-1.0 |
| morning_forest | Fester993 564436 (Forest Ambience 1.wav) | audio-final/564436__fester993__forest-ambience-1.wav (181.2 s, 48 kHz stereo PCM24) | 8 s | CC0-1.0 |
| light_wind | dropped by user | - | - | - |
| crisp_chime | keep (generated tone) | Birdi/Resources/Sounds/crisp_chime.caf | - | CC0 (generated, no download) |
| bright_birdsong | dropped by user | - | - | - |
| soft_bell | keep (generated tone) | Birdi/Resources/Sounds/soft_bell.caf | - | CC0 (generated, no download) |
| rising_tone | dropped by user | - | - | - |

Notes:

- Dropped ids (light_wind, bright_birdsong, rising_tone) get no file, start or license. Removing them from the catalog, tests and later plans (02-06) is follow-up work outside this plan.
- `audio-final/179505__anemoneblondie__espring-country-lane-robin-song.wav` was offered as a replacement for bright_birdsong. It is not chosen and is unused.
- Nothing from `audio-final/` is copied into the repo. The loop tool will write `.m4a` loops into `Birdi/Resources/Sounds/` in plan 02-06.

## Processing

Written by plan 02-06 with `python3 scripts/make_sounds.py loop --in audio-final/<file> --id <id> --out-dir Birdi/Resources/Sounds --start <start>` (length 90 s and crossfade 4 s are the tool's defaults, which supersede the old "2 second crossfade"). The gain is the single static gain the tool measured toward -20 LUFS. The seam check decodes the finished file and compares the RMS of the first and last 200 ms; both ends must be within 3 dB. The ffmpeg version is 9.0.2. Nobody has listened to these yet; the ear check (`ffplay -nodisp -loop 0 <file>`, two passes, no click at the seam) is still open for the user.

| id | source file | start | length | crossfade | gain | output duration | seam (first vs last 200 ms) |
|----|-------------|-------|--------|-----------|------|-----------------|-----------------------------|
| gentle_birds | 573080__squashy555__dawn-chorus-birdsong.wav | 418 s | 90 s | 4 s | +3.8 dB (from -23.8 LUFS) | 90.00 s | -1.55 dB |
| soft_rain | 757276__garuda1982__gentle-rain-on-leaves-with-soft-wind-and-suburban-ambience.wav | 61 s | 90 s | 4 s | +24.1 dB (from -44.1 LUFS) | 90.00 s | +0.91 dB |
| ocean_waves | 578524__samsterbirdies__calm-ocean-waves.flac | 6 s | 90 s | 4 s | +0.9 dB (from -20.9 LUFS) | 90.00 s | +1.29 dB |
| forest_stream | 333987__gluckose__stream2.wav | 30 s | 90 s | 4 s | +19.0 dB (from -39.0 LUFS) | 90.00 s | +1.45 dB |
| morning_forest | 564436__fester993__forest-ambience-1.wav | 8 s | 90 s | 4 s | +29.7 dB (from -54.2 LUFS), target -24.5 LUFS | 90.00 s | -1.28 dB |

Notes for the listening check:

- morning_forest is the quietest source by far: the whole 181 s recording sits near -60 dBFS (about -53 LUFS at its loudest). The tool refuses more than 30 dB of gain, so this loop was built with `--target-lufs -24.5` instead of the default -20. It ships at about -24.2 LUFS, roughly 4.5 dB quieter than the other four, and at that gain the recording's own noise floor is what you hear. Listen to it first; if it sounds like hiss, swap the source for one of the other morning_forest candidates (vhio 789074, xkeril 757868) and rerun the tool.
- soft_rain and forest_stream also needed 19 to 24 dB of gain, so their background noise is lifted too.
- Measured on the finished files: gentle_birds -20.0, soft_rain -19.4, ocean_waves -19.7, forest_stream -19.3 LUFS. soft_rain, ocean_waves and forest_stream reach a decoded peak of about 0 dBFS (+0.1, -0.2, -0.1), so check for crackle at high volume.
- Total size of `Birdi/Resources/Sounds`: 11,927,687 bytes (about 12 MB): the five loops are 5,529,790 bytes together, the rest is the two tones and the four spike files.

#!/usr/bin/env python3
"""Validate Birdi/Resources/Sounds/sounds.json against the files next to it (FND-04).

Fails closed: any license outside the allow-list fails, NC and ND get explicit
messages. Every violation is reported, sorted by (file, message), so the result
does not depend on entry order. The check is read-only: it never writes, renames
or deletes anything, so parallel CI jobs can run it.

Per-kind rules (D-19): a tone must be a linear PCM .caf of at most 25 seconds (AlarmKit's
limit is unconfirmed, the spike saw 20 s work), a loop must be an .m4a whose MP4 movie
duration is 60 to 180 seconds, and spike files keep their old, looser rules. The durations
are read from the file headers with the standard library only; a header that cannot be read
is a violation (fail closed), never a crash.

The final library rule (SND-01): the shipped library is exactly five loops and two tones, so
`final_library_violations` fails when any of those ids is missing or has the wrong kind or
extension. It is on by default and with `--require-final-library`; passing `--sounds-dir` alone
keeps the looser run, so tests can check a small temporary folder.

Exit codes: 0 all good, 1 violations found, 2 bad command line.
"""

import argparse
import json
import math
import os
import re
import struct
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SOUNDS_DIR = REPO_ROOT / "Birdi" / "Resources" / "Sounds"
MANIFEST_NAME = "sounds.json"

ALLOWED_LICENSES = ("CC0-1.0", "CC-BY-4.0", "CC-BY-3.0")
ALLOWED_KINDS = ("tone", "loop", "spike")
ENTRY_FIELDS = ("id", "file", "kind", "title", "author", "sourceURL", "license")
LISTED_EXTENSIONS = (".caf", ".m4a")
# The AlarmKit Lab ships one PCM WAV to test the format (FND-07); no real tone may use it.
SPIKE_ONLY_EXTENSIONS = (".wav",)
AUDIO_EXTENSIONS = (".caf", ".m4a", ".wav", ".mp3", ".aiff", ".aac")
# The shipped library (SND-01): loop ids in the pre-alarm picker's order, then the alarm tone ids.
FINAL_LOOP_IDS = ("gentle_birds", "soft_rain", "ocean_waves", "forest_stream", "morning_forest")
FINAL_TONE_IDS = ("crisp_chime", "soft_bell")
# Per-kind duration limits in seconds (D-19).
TONE_MAX_SECONDS = 25
LOOP_MIN_SECONDS = 60
LOOP_MAX_SECONDS = 180
# Header readers never load more than this much of a file or box into memory.
MAX_MOOV_BYTES = 16 * 1024 * 1024
ID_PATTERN = re.compile(r"[a-z0-9_]+")
LICENSE_TOKEN_SPLIT = re.compile(r"[^A-Za-z0-9]+")


def is_non_empty_string(value):
    return isinstance(value, str) and value.strip() != ""


def is_bare_file_name(name):
    """True for a plain file name that cannot point outside the Sounds directory (T-01-03)."""
    if "/" in name or "\\" in name or ".." in name or "\x00" in name:
        return False
    if name.startswith("."):
        return False
    return True


def entry_label(entry):
    """Stable label for an entry that does not depend on its position in the list."""
    if is_non_empty_string(entry.get("file")):
        return entry["file"]
    if is_non_empty_string(entry.get("id")):
        return "id:" + entry["id"]
    return "(unnamed entry)"


def license_violations(license_value):
    """Messages for a license string. Exact allow-list match only (T-01-02)."""
    if license_value in ALLOWED_LICENSES:
        return []
    tokens = {t.upper() for t in LICENSE_TOKEN_SPLIT.split(license_value) if t}
    messages = []
    if "NC" in tokens:
        messages.append(
            f"license '{license_value}' is non-commercial (NC) and not allowed"
        )
    if "ND" in tokens:
        messages.append(
            f"license '{license_value}' is no-derivatives (ND) and not allowed"
        )
    if not messages:
        allowed = ", ".join(ALLOWED_LICENSES)
        messages.append(
            f"license '{license_value}' is not allowed (allowed: {allowed})"
        )
    return messages


def read_exactly(handle, count, what):
    """Read `count` bytes or raise ValueError when the file ends first."""
    data = handle.read(count)
    if len(data) != count:
        raise ValueError(f"{what} is cut off")
    return data


def caf_duration_seconds(path):
    """Duration of a linear PCM CAF file in seconds. Raises ValueError on anything else.

    Walks the chunks after the 8-byte file header: `desc` gives the sample rate and the
    bytes per frame (format must be `lpcm`), `data` gives the byte length after its 4-byte
    edit count. A data size of -1 means the chunk runs to the end of the file.
    """
    rate = None
    bytes_per_frame = None
    with open(path, "rb") as handle:
        file_size = os.fstat(handle.fileno()).st_size
        magic, version, _flags = struct.unpack(">4sHH", read_exactly(handle, 8, "CAF header"))
        if magic != b"caff" or version != 1:
            raise ValueError("not a CAF version 1 file")
        while True:
            head = handle.read(12)
            if len(head) == 0:
                raise ValueError("CAF file has no data chunk")
            if len(head) != 12:
                raise ValueError("CAF chunk header is cut off")
            chunk_type, size = struct.unpack(">4sq", head)
            body_start = handle.tell()
            if chunk_type == b"desc":
                if size < 32:
                    raise ValueError("CAF desc chunk is too short")
                desc = read_exactly(handle, 32, "CAF desc chunk")
                rate, fmt, _fflags, bytes_per_packet, frames_per_packet, channels, _bits = struct.unpack(
                    ">d4sIIIII", desc
                )
                if fmt != b"lpcm":
                    raise ValueError(f"CAF format is '{fmt.decode('ascii', 'replace')}', not linear PCM")
                if frames_per_packet != 1 or bytes_per_packet == 0 or channels == 0:
                    raise ValueError("CAF desc chunk does not describe plain PCM frames")
                if not math.isfinite(rate) or rate <= 0:
                    raise ValueError("CAF sample rate is not a positive number")
                bytes_per_frame = bytes_per_packet
            elif chunk_type == b"data":
                if rate is None:
                    raise ValueError("CAF data chunk comes before the desc chunk")
                length = file_size - body_start if size == -1 else size
                if length < 4 or body_start + length > file_size:
                    raise ValueError("CAF data chunk is cut off")
                return ((length - 4) // bytes_per_frame) / rate
            if size < 0 or body_start + size > file_size:
                raise ValueError("CAF chunk extends past the end of the file")
            handle.seek(body_start + size)


def mp4_duration_seconds(path):
    """Movie duration of an MP4/M4A file in seconds, from the moov/mvhd box. Raises ValueError.

    Walks the top-level boxes (32-bit size, 64-bit size when the size field is 1, to the end
    of the file when it is 0), reads `moov`, then reads timescale and duration from `mvhd`
    (version 0 uses 32-bit fields, version 1 uses 64-bit ones).
    """
    with open(path, "rb") as handle:
        file_size = os.fstat(handle.fileno()).st_size
        position = 0
        while position < file_size:
            handle.seek(position)
            head = handle.read(8)
            if len(head) != 8:
                raise ValueError("MP4 box header is cut off")
            size, box_type = struct.unpack(">I4s", head)
            header_length = 8
            if size == 1:
                wide = handle.read(8)
                if len(wide) != 8:
                    raise ValueError("MP4 box header is cut off")
                size = struct.unpack(">Q", wide)[0]
                header_length = 16
            elif size == 0:
                size = file_size - position
            if size < header_length or position + size > file_size:
                raise ValueError("MP4 box size is invalid or extends past the end of the file")
            if box_type == b"moov":
                body_length = size - header_length
                if body_length > MAX_MOOV_BYTES:
                    raise ValueError("MP4 moov box is unreasonably large")
                return _mvhd_duration(handle.read(body_length))
            position += size
    raise ValueError("MP4 file has no moov box")


def _mvhd_duration(moov_body):
    """Seconds from the first mvhd box inside the bytes of a moov box."""
    position = 0
    while position + 8 <= len(moov_body):
        size, box_type = struct.unpack(">I4s", moov_body[position : position + 8])
        if size < 8 or position + size > len(moov_body):
            raise ValueError("MP4 moov box holds a cut-off child box")
        if box_type == b"mvhd":
            body = moov_body[position + 8 : position + size]
            if len(body) < 1:
                raise ValueError("MP4 mvhd box is empty")
            version = body[0]
            try:
                if version == 0:
                    timescale, duration = struct.unpack(">II", body[12:20])
                elif version == 1:
                    timescale, duration = struct.unpack(">IQ", body[20:32])
                else:
                    raise ValueError(f"MP4 mvhd version {version} is not supported")
            except struct.error:
                raise ValueError("MP4 mvhd box is cut off") from None
            if timescale == 0:
                raise ValueError("MP4 mvhd timescale is zero")
            return duration / timescale
        position += size
    raise ValueError("MP4 moov box has no mvhd box")


def check_kind_rules(label, kind, file_name, sounds_dir, violations):
    """Per-kind extension and duration rules (D-19). Fails closed on unreadable headers."""
    if kind == "tone":
        wanted, reader = ".caf", caf_duration_seconds
        if not file_name.endswith(wanted):
            violations.append((label, f"kind tone needs a {wanted} file (linear PCM), got '{file_name}'"))
            return
    elif kind == "loop":
        wanted, reader = ".m4a", mp4_duration_seconds
        if not file_name.endswith(wanted):
            violations.append((label, f"kind loop needs an {wanted} file, got '{file_name}'"))
            return
    else:
        return

    path = sounds_dir / file_name if sounds_dir is not None else None
    if path is None or not path.is_file():
        return  # a missing file is reported once, by collect_violations
    try:
        seconds = reader(path)
    except (ValueError, OSError) as error:
        violations.append((label, f"cannot read '{file_name}' as a {kind} file: {error}"))
        return
    if kind == "tone" and seconds > TONE_MAX_SECONDS:
        violations.append(
            (label, f"tone is {seconds:.1f} seconds long, the limit is {TONE_MAX_SECONDS} seconds")
        )
    if kind == "loop" and not LOOP_MIN_SECONDS <= seconds <= LOOP_MAX_SECONDS:
        violations.append(
            (label, f"loop is {seconds:.1f} seconds long, it must be {LOOP_MIN_SECONDS} to {LOOP_MAX_SECONDS} seconds")
        )


def check_entry(entry, violations, sounds_dir=None):
    """Validate the fields of one entry. Appends (file, message) tuples."""
    label = entry_label(entry)

    for field in ENTRY_FIELDS:
        if not is_non_empty_string(entry.get(field)):
            violations.append((label, f"field '{field}' is missing or empty"))

    sound_id = entry.get("id")
    if is_non_empty_string(sound_id) and not ID_PATTERN.fullmatch(sound_id):
        violations.append((label, f"id '{sound_id}' must match ^[a-z0-9_]+$"))

    kind = entry.get("kind")
    if is_non_empty_string(kind) and kind not in ALLOWED_KINDS:
        violations.append(
            (label, f"kind '{kind}' must be one of {', '.join(ALLOWED_KINDS)}")
        )

    file_name = entry.get("file")
    if is_non_empty_string(file_name):
        if not is_bare_file_name(file_name):
            violations.append(
                (label, f"file '{file_name}' must be a bare file name (no path parts)")
            )
        elif kind == "spike":
            if not file_name.endswith(LISTED_EXTENSIONS + SPIKE_ONLY_EXTENSIONS):
                violations.append(
                    (label, f"file '{file_name}' must end in .caf, .m4a or .wav")
                )
        elif not file_name.endswith(LISTED_EXTENSIONS):
            hint = (
                " (.wav is allowed only for kind spike)"
                if file_name.endswith(SPIKE_ONLY_EXTENSIONS)
                else ""
            )
            violations.append(
                (label, f"file '{file_name}' must end in .caf or .m4a{hint}")
            )

    if is_non_empty_string(file_name) and is_bare_file_name(file_name):
        check_kind_rules(label, kind, file_name, sounds_dir, violations)

    source_url = entry.get("sourceURL")
    if is_non_empty_string(source_url) and not source_url.startswith(
        ("https://", "generated:")
    ):
        violations.append(
            (label, f"sourceURL '{source_url}' must start with https:// or generated:")
        )

    license_value = entry.get("license")
    if is_non_empty_string(license_value):
        for message in license_violations(license_value):
            violations.append((label, message))


def check_duplicates(entries, violations):
    """Report each duplicated id or file once, independent of entry order."""
    for field in ("id", "file"):
        seen = {}
        for entry in entries:
            value = entry.get(field)
            if is_non_empty_string(value):
                seen[value] = seen.get(value, 0) + 1
        for value, count in seen.items():
            if count > 1:
                label = value if field == "file" else MANIFEST_NAME
                violations.append((label, f"duplicate {field} '{value}' ({count} entries)"))


def final_library_violations(entries):
    """(label, message) tuples for every id of the final library that is missing or mis-kinded (SND-01).

    Each loop id must be listed with kind loop and an .m4a file, each tone id with kind tone and a .caf
    file. Entries that are not objects, or have no usable id, are skipped here; `check_entry` reports them.
    """
    by_id = {}
    for entry in entries:
        if isinstance(entry, dict) and is_non_empty_string(entry.get("id")):
            by_id.setdefault(entry["id"], entry)

    violations = []
    wanted = [(sound_id, "loop", ".m4a") for sound_id in FINAL_LOOP_IDS]
    wanted += [(sound_id, "tone", ".caf") for sound_id in FINAL_TONE_IDS]
    for sound_id, kind, extension in wanted:
        label = "id:" + sound_id
        found = by_id.get(sound_id)
        if found is None:
            violations.append((label, f"final library is missing the {kind} '{sound_id}'"))
            continue
        file_name = found.get("file")
        if found.get("kind") != kind or not (is_non_empty_string(file_name) and file_name.endswith(extension)):
            violations.append(
                (label, f"'{sound_id}' must be kind {kind} with an {extension} file, got kind "
                        f"'{found.get('kind')}' and file '{file_name}'")
            )
    return violations


def list_audio_files(sounds_dir):
    """Relative POSIX paths of every audio file under the directory, nested ones included."""
    found = []
    for path in sounds_dir.rglob("*"):
        if path.is_file() and path.suffix.lower() in AUDIO_EXTENSIONS:
            found.append(path.relative_to(sounds_dir).as_posix())
    return found


def load_manifest(manifest_path, violations):
    try:
        with open(manifest_path, "r", encoding="utf-8") as handle:
            return json.load(handle)
    except FileNotFoundError:
        violations.append((MANIFEST_NAME, "manifest is missing"))
    except (OSError, UnicodeDecodeError) as error:
        violations.append((MANIFEST_NAME, f"manifest cannot be read: {error}"))
    except json.JSONDecodeError as error:
        violations.append((MANIFEST_NAME, f"manifest is not valid JSON: {error}"))
    return None


def collect_violations(sounds_dir, require_final_library=False):
    """Returns (violations, sound_count). Read-only.

    With `require_final_library` the five loops and two tones of SND-01 must all be listed.
    """
    violations = []

    if not sounds_dir.is_dir():
        violations.append((MANIFEST_NAME, f"sounds directory '{sounds_dir}' does not exist"))
        return violations, 0

    manifest = load_manifest(sounds_dir / MANIFEST_NAME, violations)
    if manifest is None:
        return violations, 0

    entries = []
    if not isinstance(manifest, dict):
        violations.append((MANIFEST_NAME, "manifest must be a JSON object"))
    else:
        version = manifest.get("schemaVersion")
        if type(version) is not int or version != 1:
            violations.append((MANIFEST_NAME, "schemaVersion must be the integer 1"))
        sounds = manifest.get("sounds")
        if not isinstance(sounds, list):
            violations.append((MANIFEST_NAME, "'sounds' must be a list"))
        else:
            for entry in sounds:
                if isinstance(entry, dict):
                    entries.append(entry)
                else:
                    violations.append((MANIFEST_NAME, "a sounds entry is not an object"))

    listed_files = set()
    for entry in entries:
        check_entry(entry, violations, sounds_dir)
        file_name = entry.get("file")
        if is_non_empty_string(file_name):
            listed_files.add(file_name)
            # Only touch the disk for names that cannot escape the directory.
            if is_bare_file_name(file_name) and not (sounds_dir / file_name).is_file():
                violations.append((file_name, "listed file is missing from the Sounds directory"))
    check_duplicates(entries, violations)
    if require_final_library:
        violations.extend(final_library_violations(entries))

    for name in list_audio_files(sounds_dir):
        if name not in listed_files:
            violations.append((name, "audio file is not listed in sounds.json"))

    return violations, len(entries)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "--sounds-dir",
        type=Path,
        default=None,
        help="directory holding sounds.json and the audio files (default: Birdi/Resources/Sounds)",
    )
    parser.add_argument(
        "--require-final-library",
        action="store_true",
        help="also require the five loops and two tones of the final library; always on without --sounds-dir",
    )
    args = parser.parse_args(argv)

    # The default run (CI, no arguments) checks the shipped folder against the full rule.
    require_final = args.require_final_library or args.sounds_dir is None
    sounds_dir = args.sounds_dir if args.sounds_dir is not None else DEFAULT_SOUNDS_DIR
    violations, count = collect_violations(sounds_dir, require_final_library=require_final)
    if violations:
        for file_name, message in sorted(violations):
            print(f"{file_name}: {message}")
        print(f"sounds.json FAILED: {len(violations)} violation(s)", file=sys.stderr)
        return 1

    print(f"sounds.json OK: {count} sounds")
    return 0


if __name__ == "__main__":
    sys.exit(main())

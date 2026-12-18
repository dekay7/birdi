#!/usr/bin/env python3
"""Validate Birdi/Resources/Sounds/sounds.json against the files next to it (FND-04).

Fails closed: any license outside the allow-list fails, NC and ND get explicit
messages. Every violation is reported, sorted by (file, message), so the result
does not depend on entry order. The check is read-only: it never writes, renames
or deletes anything, so parallel CI jobs can run it.

Exit codes: 0 all good, 1 violations found, 2 bad command line.
"""

import argparse
import json
import re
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


def check_entry(entry, violations):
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


def collect_violations(sounds_dir):
    """Returns (violations, sound_count). Read-only."""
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
        check_entry(entry, violations)
        file_name = entry.get("file")
        if is_non_empty_string(file_name):
            listed_files.add(file_name)
            # Only touch the disk for names that cannot escape the directory.
            if is_bare_file_name(file_name) and not (sounds_dir / file_name).is_file():
                violations.append((file_name, "listed file is missing from the Sounds directory"))
    check_duplicates(entries, violations)

    for name in list_audio_files(sounds_dir):
        if name not in listed_files:
            violations.append((name, "audio file is not listed in sounds.json"))

    return violations, len(entries)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "--sounds-dir",
        type=Path,
        default=DEFAULT_SOUNDS_DIR,
        help="directory holding sounds.json and the audio files (default: Birdi/Resources/Sounds)",
    )
    args = parser.parse_args(argv)

    violations, count = collect_violations(args.sounds_dir)
    if violations:
        for file_name, message in sorted(violations):
            print(f"{file_name}: {message}")
        print(f"sounds.json FAILED: {len(violations)} violation(s)", file=sys.stderr)
        return 1

    print(f"sounds.json OK: {count} sounds")
    return 0


if __name__ == "__main__":
    sys.exit(main())

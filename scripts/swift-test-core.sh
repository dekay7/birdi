#!/usr/bin/env bash
# Run the BirdiCore test suite on Linux.
# Uses a native `swift` when present, otherwise the first-party swift:6.2 image via podman.
# Fails when the exit status is non-zero or when no "Test run with N tests ... passed" line
# is printed, so an empty suite cannot pass.
set -euo pipefail

ROOT="$(git rev-parse --show-toplevel)"
PKG="$ROOT/Packages/BirdiCore"

set +e
if command -v swift >/dev/null 2>&1; then
  OUTPUT="$(swift test --package-path "$PKG" "$@" 2>&1)"
  STATUS=$?
else
  OUTPUT="$(podman run --rm -v "$PKG":/w:ro,Z docker.io/library/swift:6.2 \
    bash -c 'cp -r /w /tmp/p && cd /tmp/p && swift test "$@"' _ "$@" 2>&1)"
  STATUS=$?
fi
set -e

printf '%s\n' "$OUTPUT"

if [ "$STATUS" -ne 0 ]; then
  echo "swift-test-core: swift test exited with status $STATUS" >&2
  exit 1
fi
if ! printf '%s\n' "$OUTPUT" | grep -Eq 'Test run with [1-9][0-9]* tests?.* passed'; then
  echo "swift-test-core: no 'Test run with N tests ... passed' line found" >&2
  exit 1
fi

#!/usr/bin/env bash
# Regression guards for locked decisions and the privacy stance.
#
# Run from anywhere inside the repo; it works from the repo root. Each failing guard
# prints "GUARD FAILED: <name>: <file:line>" and the script exits 1 after running
# every guard. When all pass it prints "guards OK". Directories that do not exist
# yet are skipped, not errors.
set -euo pipefail

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

EM_DASH=$'\xe2\x80\x94'
FAILED=0

# Keep only directories that exist.
existing_dirs() {
  local d
  for d in "$@"; do
    if [ -d "$d" ]; then
      printf '%s\n' "$d"
    fi
  done
}

# Report every line of a match list as a failure of the named guard.
report() {
  local name="$1" matches="$2"
  if [ -n "$matches" ]; then
    local line
    while IFS= read -r line; do
      # grep -n output is file:line:text; show only file:line.
      printf 'GUARD FAILED: %s: %s\n' "$name" "$(printf '%s' "$line" | cut -d: -f1,2)"
    done <<<"$matches"
    FAILED=1
  fi
}

# Swift files matching an extended regex under the given directories.
swift_grep() {
  local pattern="$1"
  shift
  local dirs=()
  local d
  while IFS= read -r d; do
    dirs+=("$d")
  done < <(existing_dirs "$@")
  if [ "${#dirs[@]}" -eq 0 ]; then
    return 0
  fi
  grep -rnE --include='*.swift' --exclude-dir=.build "$pattern" "${dirs[@]}" || true
}

# Swift files containing a fixed string under the given directories.
swift_grep_fixed() {
  local needle="$1"
  shift
  local dirs=()
  local d
  while IFS= read -r d; do
    dirs+=("$d")
  done < <(existing_dirs "$@")
  if [ "${#dirs[@]}" -eq 0 ]; then
    return 0
  fi
  grep -rnF --include='*.swift' --exclude-dir=.build -e "$needle" "${dirs[@]}" || true
}

# 1. BirdiCore imports nothing but Foundation (RESEARCH Pitfall 2).
matches="$(swift_grep '^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*(public[[:space:]]+|internal[[:space:]]+)?import[[:space:]]' Packages/BirdiCore/Sources \
  | grep -vE ':[0-9]+:[[:space:]]*import[[:space:]]+Foundation[[:space:]]*$' || true)"
report "birdicore-imports-only-foundation" "$matches"

# 2. No networking or analytics code (DEC-13 zero telemetry).
matches="$(swift_grep 'URLSession|import[[:space:]]+Network|NWConnection|import[[:space:]]+(Firebase|FirebaseCore|Sentry|Mixpanel|Amplitude|TelemetryDeck|AppCenter|Segment)' Birdi BirdiWidgets Packages)"
report "no-networking-or-analytics" "$matches"

# 3. No em dash in Swift sources (copy rule, RESEARCH Pitfall 11).
dash_dirs=(Birdi BirdiWidgets)
for d in Packages/*/Sources; do
  dash_dirs+=("$d")
done
matches="$(swift_grep_fixed "$EM_DASH" "${dash_dirs[@]}")"
report "no-em-dash-in-swift" "$matches"

# 4. No SwiftData uniqueness attribute in BirdiShared (DATA-01, CloudKit-safe).
matches="$(swift_grep '@Attribute\(\.unique|#Unique' Packages/BirdiShared/Sources)"
report "no-swiftdata-unique" "$matches"

# 5. No AlarmKit relative or weekly-repeat schedule (DEC-01). Date formatting such as
#    .relative(presentation: ...) is a different API and is allowed.
matches="$(swift_grep '\.relative\(|Alarm\.Schedule\.Relative' Packages Birdi \
  | grep -vE '\.relative\([[:space:]]*presentation:' || true)"
report "no-alarmkit-relative-schedule" "$matches"

# 6. No AlarmKit entitlement key; the entitlement does not exist (RESEARCH A11).
entitlement_files=()
[ -f project.yml ] && entitlement_files+=(project.yml)
while IFS= read -r f; do
  entitlement_files+=("$f")
done < <(find . \( -name .git -o -name .build -o -name DerivedData \) -prune -o -type f -name '*.entitlements' -print | sed 's|^\./||')
if [ "${#entitlement_files[@]}" -gt 0 ]; then
  matches="$(grep -HnF 'com.apple.developer.alarmkit' "${entitlement_files[@]}" || true)"
  report "no-alarmkit-entitlement-key" "$matches"
fi

# 7. No tracked Xcode project; XcodeGen generates it (FND-01, DEC-06).
matches="$(git ls-files | grep -E '\.pbxproj$|\.xcodeproj/' | sed 's/$/:1/' || true)"
report "no-tracked-xcodeproj" "$matches"

# 8. notification-delegate-no-async-form: no async form of a UNUserNotificationCenterDelegate method (CHK-02). For an async delegate method the
#    compiler makes the Objective-C entry point itself: it awaits the body and then calls the system's
#    completion handler on whatever thread the continuation resumed on. A nonisolated body resumes on the
#    cooperative pool, so UIKit's completion path ran off the main thread and its main-thread assertion
#    aborted the app (build 3, "Are you up?" tap). The delegate methods must be the completion-handler forms
#    that call the handler from a main-actor Task. The awk program collects a declaration from the line that
#    holds `func userNotificationCenter(` to its first opening brace and flags a closing parenthesis followed
#    by `async`. It uses [ \t] and not POSIX classes because macOS awk runs this script in ci-macos.yml.
if [ -d Birdi ]; then
  matches="$(find Birdi -name '*.swift' -exec awk '
    FNR == 1 { collecting = 0 }
    collecting == 0 && /func[ \t]+userNotificationCenter[ \t]*\(/ { collecting = 1; start = FNR; decl = "" }
    collecting == 1 {
      decl = decl " " $0
      if (index($0, "{") > 0) {
        if (decl ~ /\)[ \t]*async/) { print FILENAME ":" start ":" decl }
        collecting = 0
      }
    }
  ' {} + || true)"
  report "notification-delegate-no-async-form" "$matches"
fi

if [ "$FAILED" -ne 0 ]; then
  exit 1
fi
echo "guards OK"

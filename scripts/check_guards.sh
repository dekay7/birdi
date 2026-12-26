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

# 9. gitignore-private-folders: /feedback/ and /tmp-images/ are lines of the tracked .gitignore (WR-07).
#    scripts/ci-verify.sh builds its snapshot with `git add -A` and pushes it to a public remote. `git add -A`
#    honors .gitignore, but an ignore rule that lives only in one clone's .git/info/exclude protects that
#    clone alone. Personal folders must be ignored by the tracked file so every clone is safe.
matches=""
for folder in "/feedback/" "/tmp-images/"; do
  if [ ! -f .gitignore ] || ! grep -qxF "$folder" .gitignore; then
    matches="${matches}.gitignore:1:missing ${folder}"$'\n'
  fi
done
matches="${matches%$'\n'}"
report "gitignore-private-folders" "$matches"

# 10. deploy-workflow-gated: the TestFlight deploy runs only from main and only after the checks (WR-06).
#     A bare push or a dispatch from any branch used to start the archive with the signing secrets and no
#     test in front of it. The workflow must have a `needs:` line that names both prerequisite jobs (guards
#     and core), an `if:` that requires refs/heads/main on at least three lines (one per job), and no pull
#     request trigger.
DEPLOY_WORKFLOW=".github/workflows/deploy.yml"
if [ -f "$DEPLOY_WORKFLOW" ]; then
  matches=""
  if ! grep -E '^[[:space:]]*needs:' "$DEPLOY_WORKFLOW" | grep -q 'guards' \
    || ! grep -E '^[[:space:]]*needs:' "$DEPLOY_WORKFLOW" | grep -q 'core'; then
    matches="${matches}${DEPLOY_WORKFLOW}:1:no needs line naming guards and core"$'\n'
  fi
  main_only="$(grep -cE "^[[:space:]]*if:.*github\.ref == 'refs/heads/main'" "$DEPLOY_WORKFLOW" || true)"
  if [ "${main_only:-0}" -lt 3 ]; then
    matches="${matches}${DEPLOY_WORKFLOW}:1:fewer than three jobs are limited to refs/heads/main"$'\n'
  fi
  pr_trigger="$(grep -nE '^[[:space:]]*pull_request(_target)?[[:space:]]*:' "$DEPLOY_WORKFLOW" | sed "s|^|${DEPLOY_WORKFLOW}:|" || true)"
  if [ -n "$pr_trigger" ]; then
    matches="${matches}${pr_trigger}"$'\n'
  fi
  matches="${matches%$'\n'}"
  report "deploy-workflow-gated" "$matches"
fi

# 11. scheduler-no-empty-on-read-failure: a failed read must never be taken for "nothing there" (CR-01, WR-02).
#     `(try? read) ?? []` turns a thrown fetch or a thrown AlarmKit read into an empty list, and an empty list
#     makes the resync cancel every real alarm. The scheduler and the AlarmKit engine must let a read throw,
#     and the scheduler must not call the non-throwing `liveAlarms` convenience, which swallows the failure
#     (it is for display and diagnostics only).
matches=""
for f in Birdi/Services/AlarmScheduler.swift Birdi/Services/AlarmKitEngine.swift; do
  if [ -f "$f" ]; then
    found="$(grep -HnE 'try\?.*\?\?[[:space:]]*\[[[:space:]]*\]' "$f" || true)"
    if [ -n "$found" ]; then
      matches="${matches}${found}"$'\n'
    fi
  fi
done
if [ -f Birdi/Services/AlarmScheduler.swift ]; then
  found="$(grep -HnE '\.liveAlarms\(' Birdi/Services/AlarmScheduler.swift || true)"
  if [ -n "$found" ]; then
    matches="${matches}${found}"$'\n'
  fi
fi
matches="${matches%$'\n'}"
report "scheduler-no-empty-on-read-failure" "$matches"

# 12. previews-touch-no-real-state: Settings, Diagnostics, Previews and tests never reaches real state (T-01-50).
#     A preview that reached the scheduler, the engine, the store, the wake records or the real notifiers and
#     coordinators could cancel a real follow-up alarm or write a real record. The preview seam, the lab and the
#     screen must not name any of them, and must not ask for a permission (D-08). A non-comment line that names
#     one is a failure. The BirdiCore preview file must not hold the quoted real Wake-Up Check prefix: a preview
#     id with that prefix is deleted by the next resync as stale (T-01-53). BSD grep and bash 3.2 safe.
matches=""
for f in Birdi/Services/PreviewNotifier.swift Birdi/Services/DiagnosticsPreviewLab.swift Birdi/Views/Diagnostics/PreviewsAndTestsView.swift; do
  if [ -f "$f" ]; then
    found="$(grep -nE 'requestAuthorization|resyncAll|\.scheduler|\.engine|\.library|\.container|mainContext|ModelContext|WakeRecord|WakeAlarm|ScheduledOccurrenceStore|wakeUpChecks|wakeUpPrompts|timeZoneChanges|labRegistry|\.recorder' "$f" \
      | grep -vE '^[0-9]+:[[:space:]]*//' | sed "s|^|${f}:|" || true)"
    if [ -n "$found" ]; then
      matches="${matches}${found}"$'\n'
    fi
  fi
done
PREVIEW_CORE="Packages/BirdiCore/Sources/BirdiCore/DiagnosticsPreview.swift"
if [ -f "$PREVIEW_CORE" ]; then
  found="$(grep -nF '"wakeupcheck.' "$PREVIEW_CORE" | sed "s|^|${PREVIEW_CORE}:|" || true)"
  if [ -n "$found" ]; then
    matches="${matches}${found}"$'\n'
  fi
fi
matches="${matches%$'\n'}"
report "previews-touch-no-real-state" "$matches"

# 13. no-uiscreen-main: iOS 26 deprecates the main-screen accessor, and Bedside Mode must read the screen of the
#     foreground window scene instead (02-RESEARCH Pitfalls). A non-comment line in the app that names the
#     accessor is a failure. BSD grep and bash 3.2 safe.
matches="$(swift_grep 'UIScreen[.]main' Birdi | grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' || true)"
report "no-uiscreen-main" "$matches"

# 14. audio-stays-in-bedside: no pre-alarm audio outside Bedside Mode (AUD-01), so the app declares no audio
#     background mode and only two files may configure the audio session or play:
#     Birdi/Services/AudioEngine.swift, which Bedside Mode owns, and
#     Birdi/Services/Challenges/MantraListener.swift, which holds the microphone while a Mantra challenge listens
#     (HS-05). Sound goes to the speaker, never to Bluetooth (AUD-02), so neither file may name a Bluetooth
#     category option. During a phone call the sound shares the audio with the call (AUD-03), so the mixing option
#     is allowed, but only on a line that also sets the .playback category: outside a call the category is
#     .playAndRecord, which must not mix. Comment lines do not count. BSD grep, macOS awk and bash 3.2 safe; the
#     [B], [W] and [C] keep this script from matching itself.
AUDIO_ENGINE="Birdi/Services/AudioEngine.swift"
MANTRA_LISTENER="Birdi/Services/Challenges/MantraListener.swift"
matches="$(swift_grep 'AVAudioSession|AVAudioPlayer' Birdi \
  | grep -v "^${AUDIO_ENGINE}:" \
  | grep -v "^${MANTRA_LISTENER}:" \
  | grep -vE '^[^:]+:[0-9]+:[[:space:]]*//' || true)"
for audio_file in "$AUDIO_ENGINE" "$MANTRA_LISTENER"; do
  [ -f "$audio_file" ] || continue
  bluetooth="$(grep -nE 'allow[B]luetooth' "$audio_file" || true)"
  mixing="$(grep -nE 'mix[W]ithOthers' "$audio_file" | grep -vE 'set[C]ategory\(\.playback,' || true)"
  found="$(printf '%s\n%s\n' "$bluetooth" "$mixing" \
    | grep -vE '^$|^[0-9]+:[[:space:]]*//' | sed "s|^|${audio_file}:|" || true)"
  if [ -n "$found" ]; then
    matches="${matches}"$'\n'"${found}"
  fi
done
if [ -f project.yml ]; then
  # The key's own line, or an item of the list written under it.
  found="$(awk '
    /^[ \t]*#/ { next }
    /UIBackgroundModes/ { listed = 1; if ($0 ~ /audio/) print "project.yml:" FNR ":" $0; next }
    listed == 1 {
      if ($0 ~ /^[ \t]*-/) { if ($0 ~ /audio/) print "project.yml:" FNR ":" $0 }
      else if ($0 !~ /^[ \t]*$/) { listed = 0 }
    }
  ' project.yml || true)"
  if [ -n "$found" ]; then
    matches="${matches}"$'\n'"${found}"
  fi
fi
matches="${matches#$'\n'}"
report "audio-stays-in-bedside" "$matches"

if [ "$FAILED" -ne 0 ]; then
  exit 1
fi
echo "guards OK"

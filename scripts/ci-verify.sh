#!/usr/bin/env bash
# Push a commit to GitHub, wait for one workflow's run on it, and exit with the run's result.
#
# Usage: ci-verify.sh <workflow-file> [--main]
#
#   (default)  Build a snapshot commit of the working tree without touching HEAD or the real
#              index, push it to refs/heads/ci/verify-<sha12>, wait for the run, then delete
#              the temporary remote branch on exit.
#   --main     Refuse unless the working tree is clean, then push HEAD to refs/heads/main
#              (git refuses non-fast-forward pushes, which is intended) and wait for the run.
#
# Exit codes: 0 the run succeeded, 1 the run failed or never appeared, 2 usage error,
# dirty tree in --main mode, or a signing file or secret in the commit being pushed (T-01-09).
set -euo pipefail

usage() {
  echo "usage: ci-verify.sh <workflow-file> [--main]" >&2
}

WORKFLOW="${1:-}"
MODE="${2:-}"
if [ -z "$WORKFLOW" ]; then
  usage
  exit 2
fi
case "$MODE" in
  "" | --main) ;;
  *)
    usage
    exit 2
    ;;
esac

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

TMP_INDEX=""
REMOTE_BRANCH=""

cleanup() {
  if [ -n "$TMP_INDEX" ]; then
    rm -f "$TMP_INDEX"
  fi
  if [ -n "$REMOTE_BRANCH" ]; then
    git push origin --delete "$REMOTE_BRANCH" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

if [ "$MODE" = "--main" ]; then
  if [ -n "$(git status --porcelain)" ]; then
    echo "ci-verify: refusing --main with a dirty working tree:" >&2
    git status --porcelain >&2
    exit 2
  fi
  SHA="$(git rev-parse HEAD)"
  PUSH_BRANCH="main"
else
  TMP_INDEX="$(mktemp "${TMPDIR:-/tmp}/ci-verify-index.XXXXXX")"
  cp "$(git rev-parse --git-path index)" "$TMP_INDEX"
  GIT_INDEX_FILE="$TMP_INDEX" git add -A
  TREE="$(GIT_INDEX_FILE="$TMP_INDEX" git write-tree)"
  SHA="$(git commit-tree "$TREE" -p HEAD -m "ci-verify snapshot")"
  PUSH_BRANCH="ci/verify-${SHA:0:12}"
fi

# T-01-09: never push signing material or secrets.
FORBIDDEN="$(git ls-tree -r --name-only "$SHA" | grep -E '\.p8$|\.p12$|\.mobileprovision$|\.cer$|(^|/)\.env$|AuthKey_' || true)"
if [ -n "$FORBIDDEN" ]; then
  echo "ci-verify: refusing to push, the commit contains signing or secret files:" >&2
  printf '%s\n' "$FORBIDDEN" >&2
  exit 2
fi

if [ "$MODE" = "--main" ]; then
  git push origin "HEAD:refs/heads/main"
else
  git push origin "$SHA:refs/heads/$PUSH_BRANCH"
  REMOTE_BRANCH="$PUSH_BRANCH"
fi

find_run() {
  gh run list --workflow "$WORKFLOW" --commit "$SHA" --json databaseId --jq '.[0].databaseId // empty' 2>/dev/null || true
}

wait_for_run() {
  local waited=0 id=""
  while [ "$waited" -lt 180 ]; do
    id="$(find_run)"
    if [ -n "$id" ]; then
      printf '%s' "$id"
      return 0
    fi
    sleep 10
    waited=$((waited + 10))
  done
  return 1
}

RUN_ID=""
RUN_ID="$(wait_for_run)" || RUN_ID=""

if [ -z "$RUN_ID" ] && grep -q 'workflow_dispatch' ".github/workflows/$WORKFLOW" 2>/dev/null; then
  echo "ci-verify: no run appeared for $SHA, dispatching $WORKFLOW on $PUSH_BRANCH" >&2
  gh workflow run "$WORKFLOW" --ref "$PUSH_BRANCH" || true
  RUN_ID="$(wait_for_run)" || RUN_ID=""
fi

if [ -z "$RUN_ID" ]; then
  echo "ci-verify: $WORKFLOW no run found for $SHA after waiting" >&2
  exit 1
fi

set +e
gh run watch "$RUN_ID" --exit-status --interval 20
STATUS=$?
set -e

CONCLUSION="$(gh run view "$RUN_ID" --json conclusion --jq '.conclusion' 2>/dev/null || true)"
if [ -z "$CONCLUSION" ]; then
  if [ "$STATUS" -eq 0 ]; then CONCLUSION="success"; else CONCLUSION="failure"; fi
fi

if [ "$STATUS" -ne 0 ]; then
  FAILED_LOG="$(gh run view "$RUN_ID" --log-failed 2>&1 || true)"
  printf '%s\n' "$FAILED_LOG" | tail -n 150
fi

echo "ci-verify: $WORKFLOW $CONCLUSION run $RUN_ID"
exit "$STATUS"

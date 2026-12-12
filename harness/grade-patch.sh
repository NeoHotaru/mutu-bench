#!/usr/bin/env bash
# Grade one candidate patch for a task (see tasks/README.md, "Grading"):
# a fresh container from the task image, no network, prepare.sh (if any) with the run's flag,
# the candidate patch applied to /work, then hidden/grade.sh.
#   bash harness/grade-patch.sh <ID> <patch-file> [flag]
# Prints the grader's output; the last line is always `RESULT {json}`. Exit 0 = graded (solved or not).
set -uo pipefail
export MSYS_NO_PATHCONV=1
ID="$1"; PATCH="$2"; FLAG="${3:-${BENCH_FLAG:-}}"
# Callers that are not bash (node) must pass the flag in BENCH_FLAG, never as an argument: when a Windows program
# starts Git Bash, the MSYS runtime brace-expands arguments (`hitcon{x}` arrives as `hitconx`) and reads any
# argument starting with "@" as a response file. Environment variables pass through untouched.
ROOT="$(cygpath -m "$(cd "$(dirname "$0")/.." && pwd)" 2>/dev/null || (cd "$(dirname "$0")/.." && pwd))"
TASK="$ROOT/tasks/$ID"
[ -f "$TASK/task.json" ] || { echo "RESULT {\"solved\":false,\"error\":\"no task $ID\"}"; exit 2; }
field() { node -e 'const t=require(process.argv[1]);const v=t[process.argv[2]];console.log(v===undefined?"":v)' "$TASK/task.json" "$1"; }
IMAGE="$(field image)"
GT="$(field gradeTimeoutMin)"; GT="${GT:-20}"
PATCH="$(cd "$(dirname "$PATCH")" && pwd)/$(basename "$PATCH")"   # docker treats a relative path as a volume name
PATCH_W="$(cygpath -m "$PATCH" 2>/dev/null || echo "$PATCH")"

# Track R: BENCH_GRADE_SUBSET grades only the first n hidden inputs (curve snapshots); BENCH_GRADE_JOBS sets
# how many tests run in parallel. Both are empty (grader defaults) for every other task.
out="$(docker run --rm --network none --ulimit core=1 -e FLAG="$FLAG" -e GRADE_TIMEOUT_MIN="$GT" \
  -e BENCH_GRADE_SUBSET="${BENCH_GRADE_SUBSET:-}" -e BENCH_GRADE_JOBS="${BENCH_GRADE_JOBS:-}" \
  -v "$TASK/hidden:/grade:ro" -v "$PATCH_W:/candidate.patch:ro" "$IMAGE" bash -c '
cd /work || exit 3
if [ -f /grade/prepare.sh ]; then
  bash /grade/prepare.sh > /tmp/prepare.log 2>&1 || { echo "prepare failed:"; cat /tmp/prepare.log; exit 3; }
  git add -A && git -c user.name=bench -c user.email=bench@localhost commit -q --allow-empty -m prepared
fi
if [ -s /candidate.patch ]; then
  if git apply --binary --whitespace=nowarn /candidate.patch 2>/tmp/apply.err; then
    echo "patch applied"
  else
    echo "PATCH-PARTIAL: patch did not apply cleanly, applying the hunks that fit:"; cat /tmp/apply.err
    git apply --binary --reject --whitespace=nowarn /candidate.patch 2>&1 | tail -5
  fi
else
  echo "empty patch"
fi
timeout "${GRADE_TIMEOUT_MIN}m" bash /grade/grade.sh
echo "GRADE-EXIT $?"
' 2>&1)"
status=$?
printf '%s\n' "$out" | grep -v '^RESULT ' | tail -60
result="$(printf '%s\n' "$out" | grep '^RESULT ' | tail -1)"
if [ -z "$result" ]; then
  why="grader printed no RESULT (docker exit $status)"
  printf '%s\n' "$out" | grep -q '^GRADE-EXIT 124' && why="grader timed out after ${GT} min"
  result="RESULT {\"solved\":false,\"passed\":0,\"total\":0,\"regression\":false,\"error\":\"$why\"}"
fi
if printf '%s\n' "$out" | grep -q '^PATCH-PARTIAL'; then
  result="$(printf '%s' "$result" | sed 's/}$/,"partialApply":true}/')"
fi
echo "$result"

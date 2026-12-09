#!/usr/bin/env bash
# BS7 grader (hugo #15590). Runs as `agent` in a fresh container, candidate patch already applied to /work,
# this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : tests PR #15637 added (hidden_tests.txt), in the fix's versions of
#                 tpl/tplimpl/templatestore_integration_test.go and hugolib/rebuild_test.go (hidden/files)
#   regressions : every test of ./tpl/... and ./hugolib/... that passed in 3 base runs (base_pass.txt), with
#                 the hidden files in place; tests that fail are rerun once (flaky guard).
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":0,"regression":false,"detail":"no /work"}'; exit 0; }
export PATH=/opt/go/bin:$PATH GOPROXY=off GOFLAGS=-mod=mod GOTOOLCHAIN=local
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade; mkdir -p "$LOG"

# 1. Every test file and testdata directory of the base back, test files the candidate added removed, module
#    files back; then the hidden test files in.
mapfile -t TESTFILES < <(git ls-tree -r --name-only "$BASE" | grep -E '(_test\.go$|(^|/)testdata/)')
git checkout -q "$BASE" -- "${TESTFILES[@]}" go.mod go.sum
git ls-files --others --exclude-standard -z | while IFS= read -r -d '' f; do
  case "$f" in *_test.go|*/testdata/*|testdata/*) rm -f -- "$f" ;; esac
done
cp -r /grade/files/. .

# 2. One run of the packages around the template store.
PKGS=(./tpl/... ./hugolib/...)
timeout 1800 go test -count=1 -json "${PKGS[@]}" > "$LOG/run.json" 2> "$LOG/run.err"
echo "go test exit $?"
grep -hE '"Action":"build-output"' "$LOG/run.json" | head -10 | sed -E 's/.*"Output":"([^"]*)".*/\1/'
head -5 "$LOG/run.err"

/usr/bin/python3 -I /grade/evaluate.py "$LOG/run.json" /grade/hidden_tests.txt /grade/base_pass.txt

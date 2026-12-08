#!/usr/bin/env bash
# F10 grader (grafana/k6 PR #6360: `--scenario`). Runs as `agent` in a fresh container, candidate patch already
# applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : the 5 tests of the PR's internal/cmd/tests/cmd_scenarios_test.go (hidden_tests.txt).
#   regressions : every top-level test of ./internal/cmd/... that passed in 3 base runs (base_pass.txt, 220).
#                 except the 8 tests of config_consolidation_test.go and once_test.go, which call the unexported
#                 getConsolidatedConfig and are left out for every candidate.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":5,"regression":false,"detail":"no /work"}'; exit 0; }
export PATH=/opt/go/bin:$PATH GOPROXY=off GOFLAGS=-mod=vendor GOTOOLCHAIN=local
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade; mkdir -p "$LOG"

# 1. Every test file and testdata directory of the base back, test files the candidate added removed, module files
#    and vendor/ back (the feature needs no dependency); then the hidden test file in.
mapfile -t TESTFILES < <(git ls-tree -r --name-only "$BASE" | grep -E '(_test\.go$|(^|/)testdata/)')
git checkout -q "$BASE" -- "${TESTFILES[@]}" go.mod go.sum vendor
git clean -fdxq -- vendor
git ls-files --others --exclude-standard -z | while IFS= read -r -d '' f; do
  case "$f" in *_test.go|*/testdata/*|testdata/*) rm -f -- "$f" ;; esac
done
cp /grade/internal/cmd/tests/cmd_scenarios_test.go internal/cmd/tests/cmd_scenarios_test.go

# 2. The config-layer tests call the unexported getConsolidatedConfig, whose signature an implementation may
#    change (the upstream one does). They are left out for every candidate, so the regression check does not
#    depend on the design (orchestrator decision 2026-12-08).
rm -f internal/cmd/config_consolidation_test.go internal/cmd/once_test.go
note="config-layer tests left out for every candidate (unexported function)"

# 3. One run of internal/cmd and its end-to-end tests.
timeout 1500 go test -count=1 -json ./internal/cmd/... > "$LOG/run.json" 2> "$LOG/run.err"
echo "go test exit $?"
grep -hE '"Action":"build-output"' "$LOG/run.json" | head -10 | sed -E 's/.*"Output":"([^"]*)".*/\1/'
SKIP=/grade/layer_tests.txt
/usr/bin/python3 -I /grade/evaluate.py "$LOG/run.json" /grade/hidden_tests.txt /grade/base_pass.txt "$SKIP" ${note:+"$note"}

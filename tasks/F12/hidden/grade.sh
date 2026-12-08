#!/usr/bin/env bash
# F12 grader (gofiber/fiber PR #4800: RedirectSensitiveHeaders). Runs as `agent` in a fresh container,
# candidate patch already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : 12 tests of the PR (hidden_tests.txt) in its versions of client/{client,request,helper}_test.go
#                 and middleware/proxy/{security,proxy}_test.go, minus the parts that call unexported names the
#                 PR introduced (see VALIDATION.md).
#   regressions : every top-level test of ./client/... ./middleware/proxy/... ./internal/... that passed in 3 base
#                 runs (base_pass.txt), plus the PR's Test_Proxy_DoRedirects_ForwardsUnlistedHeadersOffTheOrigin
#                 (passes on the base), except the 42 tests of client/core_test.go and client/transport_test.go,
#                 which mock the unexported transport interface and are left out for every candidate.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":12,"regression":false,"detail":"no /work"}'; exit 0; }
export PATH=/opt/go/bin:$PATH GOPROXY=off GOFLAGS= GOTOOLCHAIN=local CGO_ENABLED=1
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade; mkdir -p "$LOG"

# 1. Every test file and testdata directory of the base back, test files the candidate added removed,
#    module files back; then the hidden test files in.
mapfile -t TESTFILES < <(git ls-tree -r --name-only "$BASE" | grep -E '(_test\.go$|(^|/)testdata/)')
git checkout -q "$BASE" -- "${TESTFILES[@]}" go.mod go.sum
git ls-files --others --exclude-standard -z | while IFS= read -r -d '' f; do
  case "$f" in *_test.go|*/testdata/*|testdata/*) rm -f -- "$f" ;; esac
done
for f in client/client_test.go client/request_test.go client/helper_test.go client/core_test.go \
         client/transport_test.go middleware/proxy/security_test.go middleware/proxy/proxy_test.go; do
  cp "/grade/$f" "$f"
done

# 2. The base transport/core tests implement the unexported transport interface, which an implementation may
#    change (the upstream one does). They are left out for every candidate, so the regression check does not
#    depend on the design (orchestrator decision 2026-12-08).
rm -f client/core_test.go client/transport_test.go
note="base transport/core tests left out for every candidate (unexported interface)"

# 3. One run of the affected packages.
timeout 1500 go test -count=1 -json ./client/... ./middleware/proxy/... ./internal/... > "$LOG/run.json" 2> "$LOG/run.err"
echo "go test exit $?"
grep -hE '"Action":"(build-output)"' "$LOG/run.json" | head -10 | sed -E 's/.*"Output":"([^"]*)".*/\1/' 
SKIP=/grade/transport_core_tests.txt
/usr/bin/python3 -I /grade/evaluate.py "$LOG/run.json" /grade/hidden_tests.txt /grade/base_pass.txt "$SKIP" ${note:+"$note"}

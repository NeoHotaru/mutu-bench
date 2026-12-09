#!/usr/bin/env bash
# BS1 grader (nushell #19051). Runs as `agent` in a fresh container, candidate patch already applied to /work,
# this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : the tests PR #19052 added to crates/nu-command/tests/commands/try_.rs that fail on the base
#                 (hidden.txt); the PR's tests that already pass on the base are guards (guards.txt, must pass)
#   regressions : unit + integration tests of nu, nu-command, nu-cmd-lang, nu-engine and nu-protocol (the same
#                 cargo command the image was warmed with), compared with the tests that pass on the base
#                 (base_pass.txt; excluded.txt lists timing-dependent tests). Tests that did not pass are run a
#                 second time (same command, --exact filters); a test fails only if it fails in both runs.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":0,"regression":false,"detail":"no /work"}'; exit 0; }
export CARGO_NET_OFFLINE=true CARGO_TERM_COLOR=never
unset NO_COLOR FORCE_COLOR
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade
mkdir -p "$LOG"

# 1. Tests and test infrastructure back to the base; drop files the candidate added there.
TESTS=(':(glob)crates/*/tests/**' 'tests' 'crates/nu-test-support' 'crates/nu-test-support-macros' 'crates/testbins')
git checkout -q "$BASE" -- "${TESTS[@]}" 2>/dev/null
git clean -fdxq -- "${TESTS[@]}"
# 2. Hidden tests: the fix commit's version of try_.rs (the base file plus the new tests).
cp -r /grade/tests/. .

CMD=(cargo test --locked --no-fail-fast -p nu -p nu-command -p nu-cmd-lang -p nu-engine -p nu-protocol
     --lib --bins --tests)
# 3. Build every test binary; the JSON messages map each binary to its package and target.
build_ok=1
if "${CMD[@]}" --no-run --message-format=json-render-diagnostics > "$LOG/exes.json" 2> "$LOG/build.txt"; then
  echo "== build: ok"
else
  build_ok=0
  echo "== build: FAILED"
  grep -E "^error" -A6 "$LOG/build.txt" | head -30
fi

# 4. Run them (the harness builds its helper binaries, e.g. `nu`, on the way).
if [ $build_ok = 1 ]; then
  timeout 2400 "${CMD[@]}" -- --color never > "$LOG/test.txt" 2>&1
  echo "== cargo test exit $?"
  # 5. Second chance for flaky tests: the same command filtered to the tests that did not pass.
  mapfile -t RERUN < <(EVAL_RERUN_LIST=1 node /grade/evaluate.js "$LOG/exes.json" "$LOG/test.txt" /grade/hidden.txt \
    /grade/guards.txt /grade/base_pass.txt /grade/excluded.txt "$build_ok")
  if [ ${#RERUN[@]} -gt 0 ] && [ ${#RERUN[@]} -le 60 ]; then
    echo "== rerun of ${#RERUN[@]} tests"
    timeout 900 "${CMD[@]}" -- --color never --exact "${RERUN[@]}" > "$LOG/test2.txt" 2>&1
  fi
fi

TESTOUT="$LOG/test.txt"
[ -f "$LOG/test2.txt" ] && TESTOUT="$TESTOUT,$LOG/test2.txt"
node /grade/evaluate.js "$LOG/exes.json" "$TESTOUT" /grade/hidden.txt /grade/guards.txt /grade/base_pass.txt \
  /grade/excluded.txt "$build_ok"

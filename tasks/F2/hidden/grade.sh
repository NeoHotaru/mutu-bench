#!/usr/bin/env bash
# F2 grader (BurntSushi/ripgrep PR #3462: --in / --in0). Runs as `agent` in a fresh container, candidate patch
# already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : the 6 tests of the PR's tests/input.rs that fail on the base (hidden_tests.txt).
#   regressions : every test of run-tests.sh that passed in 3 base runs with the hidden files in place
#                 (base_pass.txt): ripgrep's integration tests, including the PR's 20 other tests in
#                 tests/input.rs, which already pass on the base (mostly "exit code 2" checks), and the unit and
#                 integration tests of the other workspace crates.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"no /work"}'; exit 0; }
export PATH=/opt/cargo/bin:$PATH CARGO_HOME=/opt/cargo RUSTUP_HOME=/opt/rustup CARGO_NET_OFFLINE=true
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. ripgrep's integration tests (tests/) and every crate's tests/ directory back to the base; files the candidate
#    added there removed. Then the hidden versions of tests/{input,tests,util}.rs in.
mapfile -t TESTDIRS < <(git ls-tree -d -r --name-only "$BASE" | grep -E '(^|/)tests$')
git checkout -q "$BASE" -- "${TESTDIRS[@]}"
git clean -fdxq -- "${TESTDIRS[@]}"
cp /grade/tests/input.rs /grade/tests/tests.rs /grade/tests/util.rs tests/

# 2. One test run.
bash /grade/run-tests.sh > /tmp/grade.log 2>&1
grep -E '^error(\[|:)|^test result|FAILED' /tmp/grade.log | head -20

/usr/bin/python3 -I /grade/evaluate.py /grade/hidden_tests.txt /grade/base_pass.txt /tmp/grade.log -- bash /grade/run-tests.sh

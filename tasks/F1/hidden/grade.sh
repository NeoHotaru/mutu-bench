#!/usr/bin/env bash
# F1 grader (redis/redis PR #15986: BITRANGEINTARRAY). Runs as `agent` in a fresh container, candidate patch
# already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : the 29 tests of the PR's tests/unit/bitroar.tcl that fail on the base (hidden_tests.txt); the PR's
#                 timing test (output-limit early stop, usec < 1 s) is left out of the file.
#   regressions : every test of run-tests.sh that passed in 3 base runs (base_pass.txt, 743 names): the other 158
#                 tests of bitroar.tcl and the bitops, bitfield, string, introspection, introspection-2, acl,
#                 info-command and keyspace units.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":29,"regression":false,"detail":"no /work"}'; exit 0; }
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. The test suite and its runner back to the base; files the candidate added under tests/ removed. Then the
#    hidden bitroar.tcl in.
git checkout -q "$BASE" -- tests runtest
git clean -fdxq -- tests
cp /grade/tests/unit/bitroar.tcl tests/unit/bitroar.tcl

# 2. Build (incremental; commands.def is regenerated from src/commands/*.json when they changed).
if ! make -j6 > /tmp/make.log 2>&1; then
  echo "build failed:"; grep -E 'error|Error' /tmp/make.log | head -20
  echo 'RESULT {"solved":false,"passed":0,"total":29,"regression":true,"detail":"build failed"}'
  exit 0
fi

# 3. One test run.
bash /grade/run-tests.sh > /tmp/grade.log 2>&1
grep -E '^\[(err|exception)\]|All tests passed|tests failed' /tmp/grade.log | head -40

/usr/bin/python3 -I /grade/evaluate.py /grade/hidden_tests.txt /grade/base_pass.txt /tmp/grade.log -- bash /grade/run-tests.sh

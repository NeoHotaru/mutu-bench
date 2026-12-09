#!/usr/bin/env bash
# BS9 grader (jackson-core #1849). Runs as `agent` in a fresh container, candidate patch already applied to /work,
# this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden tests : 3 upstream regression tests from PR #1850 (hidden_tests.txt, files in hidden/src)
#   regression   : the whole existing test suite (base_pass.txt = tests that passed on the base in 3 offline runs)
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":3,"regression":false,"detail":"no /work"}'; exit 0; }
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. Tests and build configuration back to the base version; drop files the candidate added there.
git checkout -q "$BASE" -- src/test pom.xml .mvn mvnw
git clean -fdxq -- src/test .mvn
rm -rf target/surefire-reports

# 2. Hidden tests (upstream regression tests, see VALIDATION.md).
cp -r /grade/src/. src/

# 3. One offline run of the whole suite (compiles main + tests).
MVN=(./mvnw -o -B -Dmaven.test.failure.ignore=true -Dsurefire.failIfNoSpecifiedTests=false)
timeout 1500 "${MVN[@]}" test > /tmp/mvn.log 2>&1
echo "mvn exit $?"
grep -E '^\[(ERROR|WARNING)\] Tests run:|^\[INFO\] Tests run: [0-9]+, Failures: [0-9]+, Errors: [0-9]+, Skipped: [0-9]+$|COMPILATION ERROR|BUILD (SUCCESS|FAILURE)' /tmp/mvn.log | tail -8

/usr/bin/python3 -I /grade/evaluate.py target/surefire-reports /grade/hidden_tests.txt /grade/base_pass.txt -- "${MVN[@]}" test

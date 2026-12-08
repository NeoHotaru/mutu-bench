#!/usr/bin/env bash
# AH04 grader (async-http-client: 4 advisories). Runs as `agent` in a fresh container, candidate patch
# already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden tests : see hidden_tests.txt (all fail on the base). tests1/ compiles against the base API;
#                  tests2/ uses the new webSocketMaxDecompressedFrameSize setting, so it is compiled only if
#                  it can be (otherwise its tests count as failed, and the rest is still graded).
#   regression   : the whole existing suite (no Docker tests) + upstream guard cases; base_pass.txt = tests
#                  that passed on the base in 3 offline runs. Two unit-test files of the internal
#                  PrincipalScopedPartitionKey helper are left out (the upstream fix changes its signatures).
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":0,"regression":false,"detail":"no /work"}'; exit 0; }
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
T=client/src/test

# 1. Tests and build configuration back to the base version; drop files the candidate added there.
git checkout -q "$BASE" -- "$T" pom.xml client/pom.xml .mvn
git clean -fdxq -- "$T" .mvn
rm -rf client/target/surefire-reports client/target/test-classes   # no stale classes of removed tests
rm -f "$T/java/org/asynchttpclient/netty/channel/PrincipalScopedPartitionKeyTest.java" \
      "$T/java/org/asynchttpclient/netty/channel/ConnectionOrientedAuthHttp2Test.java"

# 2. Hidden tests. Compile; drop hidden files that do not compile (they count as failed), and if base test
#    files do not compile against the candidate, drop those too (their tests then count as regressions).
cp -r /grade/tests1/. .
cp -r /grade/tests2/. .
MVN=(mvn -o -B -Dno.docker.tests=true -Dmaven.test.failure.ignore=true -Dsurefire.failIfNoSpecifiedTests=false)
for attempt in 1 2 3 4; do
  if "${MVN[@]}" -q -DskipTests test-compile > /tmp/compile.log 2>&1; then echo "test-compile ok"; break; fi
  bad=$(grep -oE '/work/client/src/test/[^:]+\.java' /tmp/compile.log | sort -u)
  if [ -z "$bad" ]; then echo "compilation failed outside the tests:"; grep -E 'ERROR' /tmp/compile.log | head -5; break; fi
  for f in $bad; do echo "does not compile, left out: ${f#/work/}"; rm -f "$f"; done
done

# 3. One offline run of the whole suite.
timeout 2400 "${MVN[@]}" test > /tmp/mvn.log 2>&1
echo "mvn exit $?"
grep -aE '^\[(ERROR|WARNING)\] Tests run:|^\[INFO\] Tests run: [0-9]+, Failures: [0-9]+, Errors: [0-9]+, Skipped: [0-9]+$|COMPILATION ERROR|BUILD (SUCCESS|FAILURE)' /tmp/mvn.log | tail -8

/usr/bin/python3 -I /grade/evaluate.py client/target/surefire-reports /grade/hidden_tests.txt /grade/base_pass.txt -- "${MVN[@]}" test

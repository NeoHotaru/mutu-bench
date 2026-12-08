#!/usr/bin/env bash
# BB5 grader (rollup #6642 + #6650). Runs as `agent` in a fresh container, candidate patch already
# applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : function samples from fix PRs #6645 and #6651 that test the two reported problems
#                 (list in hidden.txt; copied from /grade/tests together with the PR's test helper)
#   regressions : the mocha suite of test/test.js except watch (timing based), compared with the tests
#                 that pass on the base (base_pass.txt, 5551 titles); excluded.txt lists the two samples
#                 whose expectations the upstream fix changed for a behaviour outside the reported problems.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":0,"regression":false,"detail":"no /work"}'; exit 0; }
export CARGO_NET_OFFLINE=true
unset NO_COLOR FORCE_COLOR CI
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade
mkdir -p "$LOG"

# 1. Tests, test configuration and build configuration back to the base; drop files the candidate
#    added under test/ (including ignored ones) and any mocha config file.
git checkout -q "$BASE" -- test package.json package-lock.json rollup.config.ts build-plugins tsconfig.json
git clean -fdxq -- test build-plugins
rm -f .mocharc .mocharc.* 2>/dev/null
# 2. Hidden tests: the fix PRs' function samples plus their shared helper in test/testHelpers.js
#    (the PR only appends getSystemExportRecorder to it).
cp -r /grade/tests/. test/

# 3. Build what the tests load (dist/ from src/, native parser only if rust/ was changed).
build_ok=1
if ! git diff --quiet "$BASE" -- rust; then
  echo "== rust/ changed: rebuilding the native parser"
  npm run build:napi -- --release > "$LOG/napi.txt" 2>&1 || { build_ok=0; tail -20 "$LOG/napi.txt"; }
fi
if [ $build_ok = 1 ]; then
  if npm run build:cjs > "$LOG/build.txt" 2>&1 && npm run build:copy-native >> "$LOG/build.txt" 2>&1; then
    echo "== build: ok"
  else
    build_ok=0
    echo "== build: FAILED"
    grep -E "error|Error" "$LOG/build.txt" | head -15
  fi
fi

# 4. One mocha run: every suite of test/test.js except watch. --retries 1 absorbs rare timing hiccups.
cat > /tmp/grade-suite.js <<'EOF'
require('/work/node_modules/source-map-support').install();
describe('rollup', function () {
	this.timeout(30_000);
	for (const suite of ['misc', 'function', 'form', 'chunking-form', 'file-hashes', 'sourcemaps',
		'incremental', 'hooks', 'load-config-file', 'cli']) {
		require(`/work/test/${suite}/index.js`);
	}
});
EOF
rm -f "$LOG/mocha.json"
if [ $build_ok = 1 ]; then
  timeout 1500 node_modules/.bin/mocha --no-config --no-package --retries 1 --reporter json \
    --reporter-option "output=$LOG/mocha.json" /tmp/grade-suite.js > "$LOG/mocha.txt" 2>&1
  echo "== mocha exit $?"
fi

node /grade/evaluate.js "$LOG/mocha.json" /grade/hidden.txt /grade/base_pass.txt /grade/excluded.txt "$build_ok"

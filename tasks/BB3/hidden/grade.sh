#!/usr/bin/env bash
# BB3 grader (babel #18369 + #18355 + #18512). Runs as `agent` in a fresh container, candidate patch already
# applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : exec fixtures (compile with the plugin, run, check runtime behaviour) from fix PRs #18371,
#                 #18490 and #18527 that fail on the base (hidden.txt), plus the PRs' exec fixtures that already
#                 pass on the base (guards.txt: must still pass, counted as regression guards)
#   regressions : the whole jest suite (every package), compared with the tests that pass on the base
#                 (base_pass.txt; excluded.txt lists timing-dependent tests). Files holding a test that did not
#                 pass run a second time, and a test fails only if it fails in both runs. Exact-output comparisons
#                 (output.js, stdout/stderr, source maps) are not graded: the run uses OVERWRITE=true, under which
#                 the fixture runner rewrites those files instead of failing, so any other correct output is
#                 accepted; exec fixtures and every other assertion count.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":0,"regression":false,"detail":"no /work"}'; exit 0; }
export CI=true YARN_ENABLE_NETWORK=0
unset NO_COLOR FORCE_COLOR OVERWRITE
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade
mkdir -p "$LOG"

# 1. Tests and test configuration back to the base; drop files the candidate added in test folders.
TESTS=(':(glob)packages/*/test/**' ':(glob)codemods/*/test/**' ':(glob)eslint/*/test/**' 'jest.config.ts')
git checkout -q "$BASE" -- "${TESTS[@]}" 2>/dev/null
git clean -fdxq -- "${TESTS[@]}"
# 2. Hidden tests (fixture folders only; the suites' existing options.json files are base files).
cp -r /grade/tests/. .

# 3. Install again only if the candidate changed a manifest or the lockfile (offline, from the yarn cache;
#    --no-immutable because CI=true would otherwise refuse to update the lockfile).
build_ok=1
if ! git diff --quiet "$BASE" -- yarn.lock ':(glob)**/package.json'; then
  echo "== manifests changed: yarn install (offline)"
  yarn install --no-immutable > "$LOG/install.txt" 2>&1 || { build_ok=0; echo "== yarn install FAILED"; tail -15 "$LOG/install.txt"; }
fi
# 4. Build lib/ the way `make build-no-bundle` does (incremental: only sources newer than lib/ are compiled).
#    build-no-bundle runs twice so that a regenerated packages/babel-helpers/src/helpers-generated.ts is compiled.
if [ $build_ok = 1 ]; then
  if (export BABEL_ENV=development; yarn gulp build-dev && yarn gulp build-no-bundle \
       && cd packages/babel-plugin-transform-runtime && node scripts/build-dist.ts) > "$LOG/build.txt" 2>&1; then
    echo "== build: ok"
  else
    build_ok=0
    echo "== build: FAILED"
    grep -iE "error" "$LOG/build.txt" | head -15
  fi
fi

# 5. One run of the whole jest suite (the hidden fixtures are picked up by their packages' test/index.js).
rm -f "$LOG/jest.json"
if [ $build_ok = 1 ]; then
  OVERWRITE=true timeout 1500 node_modules/.bin/jest --maxWorkers=6 --json \
    --outputFile="$LOG/jest.json" > "$LOG/jest.txt" 2>&1
  echo "== jest exit $?"
  # 6. Second chance for flaky tests: run once more (2 workers) every test file that holds a hidden test, guard or
  #    base-passing test that did not pass; a test fails only if it fails in both runs.
  mapfile -t RERUN < <(EVAL_RERUN_LIST=1 node /grade/evaluate.js "$LOG/jest.json" /grade/hidden.txt \
    /grade/guards.txt /grade/base_pass.txt /grade/excluded.txt "$build_ok")
  if [ ${#RERUN[@]} -gt 0 ] && [ ${#RERUN[@]} -le 60 ]; then
    echo "== rerun of ${#RERUN[@]} test files"
    OVERWRITE=true timeout 600 node_modules/.bin/jest --maxWorkers=2 --json --outputFile="$LOG/jest2.json" \
      --runTestsByPath "${RERUN[@]}" > "$LOG/jest2.txt" 2>&1
  fi
fi

REPORTS="$LOG/jest.json"
[ -f "$LOG/jest2.json" ] && REPORTS="$REPORTS,$LOG/jest2.json"
node /grade/evaluate.js "$REPORTS" /grade/hidden.txt /grade/guards.txt /grade/base_pass.txt \
  /grade/excluded.txt "$build_ok"

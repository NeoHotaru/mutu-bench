#!/usr/bin/env bash
# BS8 grader (ripgrep issue #3593). Runs as `agent` in a fresh container, candidate patch already applied.
#   hidden tests (3):
#     integration  regression::r3593                       (tests/regression.rs of fix PR #3602)
#     grep-searcher hidden_3593::regression_3593_invert_max_count_after_context
#     grep-searcher hidden_3593::regression_3593_invert_max_count_after_context_chunks
#       (the PR's two glue.rs unit tests, moved into their own module, byte counts not compared)
#   regressions : `cargo test --workspace --features pcre2` (as in upstream CI), every test except the
#                 hidden ones; all pass on the base.
set -u
cd /work || exit 3
export CARGO_NET_OFFLINE=true CARGO_TERM_COLOR=never RUST_BACKTRACE=0 RUSTUP_TOOLCHAIN=1.99.0 NO_COLOR=1 CLICOLOR=0
unset CARGO_TARGET_DIR RUSTFLAGS RUSTDOCFLAGS CARGO_BUILD_RUSTFLAGS CARGO_ENCODED_RUSTFLAGS RIPGREP_CONFIG_PATH
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade
mkdir -p "$LOG"

# 1. Reset every integration-test directory and cargo config directory to the base (drops edited and
#    added files), then put the hidden tests in.
TEST_DIRS=$(git ls-tree -r --name-only "$BASE" | grep -oE '^(crates/[^/]+/)?tests/' | sort -u)
for d in $TEST_DIRS; do rm -rf "$d"; done
git checkout -q "$BASE" -- $TEST_DIRS
find /work -path /work/target -prune -o -type d -name .cargo -print | while read -r d; do rm -rf "$d"; done
git ls-tree -d --name-only "$BASE" .cargo | grep -q . && git checkout -q "$BASE" -- .cargo
cp /grade/tests/regression.rs tests/regression.rs
cp /grade/hidden_3593.rs crates/searcher/src/hidden_3593.rs
grep -qx 'mod hidden_3593;' crates/searcher/src/lib.rs || printf '\n#[cfg(test)]\nmod hidden_3593;\n' >> crates/searcher/src/lib.rs

# 2. Hidden tests.
passed=0
failing=""
cargo test --features pcre2 --test integration -- --exact regression::r3593 > "$LOG/hidden-int.txt" 2>&1
if grep -qE '^test regression::r3593 \.\.\. ok$' "$LOG/hidden-int.txt"; then passed=$((passed+1)); else failing="$failing r3593"; fi
cargo test -p grep-searcher --lib -- hidden_3593:: > "$LOG/hidden-unit.txt" 2>&1
for t in regression_3593_invert_max_count_after_context regression_3593_invert_max_count_after_context_chunks; do
  if grep -qE "^test hidden_3593::$t \.\.\. ok$" "$LOG/hidden-unit.txt"; then passed=$((passed+1)); else failing="$failing $t"; fi
done
echo "== hidden tests: $passed/3 pass${failing:+ (failing:$failing)}"
for f in hidden-int hidden-unit; do
  grep -E "^error(\[|:)" "$LOG/$f.txt" | head -10
  sed -n '/^---- /,/^failures:$/p' "$LOG/$f.txt" | head -30
done

# 3. Regression suite: the whole workspace with PCRE2, hidden tests skipped (counted above).
regression=false
failed_list=""
if cargo test --no-fail-fast --workspace --features pcre2 -- --skip hidden_3593:: --skip regression::r3593 \
     > "$LOG/suite.txt" 2>&1; then
  echo "== workspace suite: ok ($(grep -oE '[0-9]+ passed' "$LOG/suite.txt" | awk '{s+=$1} END {print s+0}') passed)"
else
  regression=true
  failed_list=$(grep -oE '^test .+ \.\.\. FAILED$' "$LOG/suite.txt" | sed -E 's/^test (.+) \.\.\. FAILED$/\1/' | sort -u | head -20 | tr '\n' ' ')
  [ -z "$failed_list" ] && failed_list="(build failed)"
  echo "== workspace suite: REGRESSION: $failed_list"
  grep -E "^error(\[|:)" "$LOG/suite.txt" | head -10
fi

[ $passed = 3 ] && [ $regression = false ] && solved=true || solved=false
detail="hidden $passed/3${failing:+ (fail:$failing)}"
[ $regression = true ] && detail="$detail; regressions: $(echo "$failed_list" | tr -d '"\\' | cut -c1-300)"
echo "RESULT {\"solved\":$solved,\"passed\":$passed,\"total\":3,\"regression\":$regression,\"detail\":\"$detail\"}"

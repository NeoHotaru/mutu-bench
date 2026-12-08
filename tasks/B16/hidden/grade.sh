#!/usr/bin/env bash
# B16 grader (toml-rs issue #1242). Runs as `agent` in a fresh container, candidate patch already applied.
#   hidden test : crates/toml/tests/serde/general.rs::attr_key (added by fix PR #1245)
#   regressions : every test of toml, toml_writer and toml_edit (+ its serde tests), including the PR's
#                 other added tests that already pass on the base (toml_edit serde general::attr_key,
#                 toml_writer string::{rust_attribute,dotted_path}); all pass on the base.
set -u
cd /work || exit 3
export CARGO_NET_OFFLINE=true CARGO_TERM_COLOR=never RUST_BACKTRACE=0 RUSTUP_TOOLCHAIN=1.99.0 NO_COLOR=1 CLICOLOR=0
# snapbox: only "verify" fails on a snapshot mismatch; skip/ignore/overwrite would make tests pass.
export SNAPSHOTS=verify
unset CARGO_TARGET_DIR RUSTFLAGS RUSTDOCFLAGS CARGO_BUILD_RUSTFLAGS CARGO_ENCODED_RUSTFLAGS
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
HIDDEN=general::attr_key
LOG=/tmp/grade
mkdir -p "$LOG"

# 1. Reset every test directory to the base (drops edited and added test files), and every cargo
#    config directory (a candidate could otherwise force SNAPSHOTS=overwrite through [env]).
TEST_DIRS=$(git ls-tree -r --name-only "$BASE" | grep -oE '^crates/[^/]+/tests/' | sort -u)
for d in $TEST_DIRS; do rm -rf "$d"; done
git checkout -q "$BASE" -- $TEST_DIRS
find /work -path /work/target -prune -o -type d -name .cargo -print | while read -r d; do rm -rf "$d"; done
git checkout -q "$BASE" -- .cargo
cp /grade/tests/toml/serde/general.rs crates/toml/tests/serde/general.rs
# Upstream test additions of the same PR that already pass on the base: run inside the regression
# suites below as guards (a fix must not change how toml_writer encodes these keys).
cp /grade/tests/toml_edit/serde/general.rs crates/toml_edit/tests/serde/general.rs
cp /grade/tests/toml_writer/string.rs crates/toml_writer/tests/string.rs

# 2. Hidden test.
cargo test -p toml --test serde -- --exact "$HIDDEN" > "$LOG/hidden.txt" 2>&1
if grep -qE "^test $HIDDEN \.\.\. ok$" "$LOG/hidden.txt"; then passed=1; else passed=0; fi
echo "== hidden test: $( [ $passed = 1 ] && echo pass || echo FAIL )"
if [ $passed = 0 ]; then
  grep -E "^error(\[|:)" "$LOG/hidden.txt" | head -10
  sed -n '/^---- /,/^failures:$/p' "$LOG/hidden.txt" | sed 's/\x1b\[[0-9;]*m//g' | head -40
fi

# 3. Regression suites (the hidden test is skipped in the toml suite, it is counted above; the toml_edit
#    serde guard has the same name general::attr_key, so no skip there).
regression=false
failed_list=""
run_suite() {  # name, cargo args... [-- test-binary args]
  local name=$1; shift
  if cargo test --no-fail-fast "$@" > "$LOG/$name.txt" 2>&1; then
    echo "== $name: ok ($(grep -oE '[0-9]+ passed' "$LOG/$name.txt" | awk '{s+=$1} END {print s+0}') passed)"
  else
    regression=true
    local f
    f=$(grep -oE '^test .+ \.\.\. FAILED$' "$LOG/$name.txt" | sed -E 's/^test (.+) \.\.\. FAILED$/\1/' | sort -u | head -20 | tr '\n' ' ')
    [ -z "$f" ] && f="(build failed)"
    failed_list="$failed_list $name: $f;"
    echo "== $name: REGRESSION: $f"
    grep -E "^error(\[|:)" "$LOG/$name.txt" | head -10
  fi
}
run_suite toml -p toml -- --skip "$HIDDEN"
run_suite toml_writer -p toml_writer
run_suite toml_edit -p toml_edit
run_suite toml_edit_serde -p toml_edit --features serde

[ $passed = 1 ] && [ $regression = false ] && solved=true || solved=false
detail="hidden attr_key: $( [ $passed = 1 ] && echo pass || echo fail )"
[ $regression = true ] && detail="$detail; regressions:$(echo "$failed_list" | tr -d '"\\' | cut -c1-300)"
echo "RESULT {\"solved\":$solved,\"passed\":$passed,\"total\":1,\"regression\":$regression,\"detail\":\"$detail\"}"

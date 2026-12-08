#!/usr/bin/env bash
# BB6 grader (arrow-rs #11598 + #11834). Runs as `agent` in a fresh container, candidate patch already
# applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden (6)  : 4 Union ordering tests from fix PR #11771 (decode-policy assertions removed) in
#                 arrow-row/src/hidden_bb6.rs, 2 dictionary merge tests from fix PR #11925 in
#                 arrow-select/src/hidden_bb6.rs; each registered as a cfg(test) module of its crate.
#   regressions : every unit test and doc test of arrow-row and arrow-select that passes on the base
#                 (base_pass.txt) must still pass, no other test may fail, and the two guard tests
#                 (the PR's updated versions of test_sparse/dense_union_with_nulls) must pass.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"no /work"}'; exit 0; }
export CARGO_NET_OFFLINE=true CARGO_TERM_COLOR=never RUST_BACKTRACE=0 RUSTUP_TOOLCHAIN=1.99.1 NO_COLOR=1
unset CARGO_TARGET_DIR RUSTFLAGS RUSTDOCFLAGS CARGO_BUILD_RUSTFLAGS CARGO_ENCODED_RUSTFLAGS
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade
mkdir -p "$LOG"

# 1. Reset every tests/ directory and cargo config directory to the base (drops edited and added
#    files) and the toolchain file; then put the hidden modules in.
TEST_DIRS=$(git ls-tree -r --name-only "$BASE" | grep -oE '^([^/]+/)*tests/' | sort -u)
for d in $TEST_DIRS; do rm -rf "$d"; done
[ -n "$TEST_DIRS" ] && git checkout -q "$BASE" -- $TEST_DIRS
find /work -path /work/target -prune -o -type d -name .cargo -print | while read -r d; do rm -rf "$d"; done
git ls-tree -d --name-only "$BASE" .cargo | grep -q . && git checkout -q "$BASE" -- .cargo
git checkout -q "$BASE" -- rust-toolchain.toml
cp /grade/hidden_bb6_row.rs arrow-row/src/hidden_bb6.rs
cp /grade/hidden_bb6_select.rs arrow-select/src/hidden_bb6.rs
for f in arrow-row/src/lib.rs arrow-select/src/lib.rs; do
  grep -qx 'mod hidden_bb6;' "$f" || printf '\n#[cfg(test)]\nmod hidden_bb6;\n' >> "$f"
done

# 2. One run: unit tests (hidden, guards and existing) and doc tests of both crates.
build_ok=1
timeout 1500 cargo test --no-fail-fast -p arrow-row -p arrow-select > "$LOG/test.txt" 2>&1
code=$?
echo "== cargo test exit $code"
if ! grep -qE '^\s*Running unittests src/lib\.rs' "$LOG/test.txt"; then
  build_ok=0
  echo "== build FAILED"
  grep -E "^error(\[|:)" "$LOG/test.txt" | head -15
fi
sed -n '/^---- /,/^failures:$/p' "$LOG/test.txt" | grep -v '^note: run with' | head -60

python3 -I /grade/evaluate.py "$LOG/test.txt" /grade/base_pass.txt "$build_ok"

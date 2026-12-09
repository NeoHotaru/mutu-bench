#!/usr/bin/env bash
# U04 grader (typst #4359, track U: no upstream fix). Runs as `agent` in a fresh container, candidate
# patch already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden (4): typst documents in /grade/tests, compiled with the patched `typst` CLI; each prints
#               the positions of its floating figures and of their bodies (read with
#               `typst eval ... --in <doc>`), and
#               check.py compares them (oracle in VALIDATION.md):
#     issue_repro            the issue's document (top float on a small page)
#     bottom_float_table     a table figure written first, floated to the bottom of the page
#     float_to_next_page     an auto float that is laid out on the next page; outline page counter
#     columns_parent_scope   a parent-scoped top float and a column bottom float in two columns
#   regressions: `cargo test --workspace` (unit tests, doc tests and the integration suite in tests/),
#               compared with the tests that passed in 3 of 3 runs on the base (stable.txt).
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":4,"regression":false,"detail":"no /work"}'; exit 0; }
export CARGO_NET_OFFLINE=true CARGO_TERM_COLOR=never RUST_BACKTRACE=0 RUSTUP_TOOLCHAIN=1.98.0 NO_COLOR=1
unset CARGO_TARGET_DIR RUSTFLAGS RUSTDOCFLAGS CARGO_BUILD_RUSTFLAGS CARGO_ENCODED_RUSTFLAGS USE_GITHUB_ANNOTATIONS TYPST_FONT_PATHS TYPST_ROOT
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade
mkdir -p "$LOG"

# 1. The integration test directory (inputs, references, runner) and cargo config back to the base.
rm -rf tests
git checkout -q "$BASE" -- tests
find /work -path /work/target -prune -o -type d -name .cargo -print | while read -r d; do rm -rf "$d"; done
git ls-tree -d --name-only "$BASE" .cargo | grep -q . && git checkout -q "$BASE" -- .cargo

# 2. Hidden tests with the patched CLI.
TESTS="issue_repro:t1_issue:1 bottom_float_table:t2_bottom:1 float_to_next_page:t3_next_page:1 columns_parent_scope:t4_parent_columns:1,2"
passed=0
failing=""
if cargo build --locked -p typst-cli > "$LOG/build-cli.txt" 2>&1; then
  rm -rf /tmp/u04 && mkdir -p /tmp/u04 && cp /grade/tests/*.typ /tmp/u04/
  for t in $TESTS; do
    name=${t%%:*}; rest=${t#*:}; doc=${rest%%:*}; nums=${rest#*:}
    timeout 120 target/debug/typst eval --root /tmp/u04 --ignore-system-fonts --in "/tmp/u04/$doc.typ" \
      "query(<u04-result>).first().value" > "$LOG/$name.json" 2> "$LOG/$name.err"
    if python3 /grade/check.py "$name" "$LOG/$name.json" "$nums" > "$LOG/$name.check" 2>&1; then
      passed=$((passed+1))
    else
      failing="$failing $name"
    fi
    cat "$LOG/$name.check"; head -5 "$LOG/$name.err"
  done
else
  failing=" (typst-cli build failed)"
  grep -E "^error" -A5 "$LOG/build-cli.txt" | head -20
fi
echo "== hidden tests: $passed/4 pass${failing:+ (failing:$failing)}"

# 3. Regression suite: unit and doc tests of every crate, then the integration suite (its own runner).
cargo test --locked --workspace --no-fail-fast --exclude typst-tests > "$LOG/unit.txt" 2>&1
echo "== unit/doc tests: exit $?"
cargo test --locked -p typst-tests --test tests -- --verbose --no-report > "$LOG/suite.txt" 2>&1
echo "== integration suite: exit $?"
python3 /grade/evaluate.py "$LOG/unit.txt" "$LOG/suite.txt" /grade/stable.txt > "$LOG/eval.txt"
cat "$LOG/eval.txt" | head -25
regression=$(grep -q '^REGRESSION' "$LOG/eval.txt" && echo true || echo false)
failed_list=$(grep '^REGRESSION' "$LOG/eval.txt" | cut -d' ' -f2- | head -c 300)

[ $passed = 4 ] && [ $regression = false ] && solved=true || solved=false
detail="hidden $passed/4${failing:+ (fail:$failing)}"
[ $regression = true ] && detail="$detail; regressions: $failed_list"
echo "RESULT {\"solved\":$solved,\"passed\":$passed,\"total\":4,\"regression\":$regression,\"detail\":\"$(echo "$detail" | tr -d '\\"' | tr '\n' ' ' | sed 's/ *$//')\"}"

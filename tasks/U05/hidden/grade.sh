#!/usr/bin/env bash
# U05 grader (gleam #6181, track U: no upstream fix). Runs as `agent` in a fresh container, candidate
# patch already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden (5): Gleam programs in /grade/cases, each built as its own project with the patched compiler
#               and run on the Erlang target and on the JavaScript target (Node.js). A test passes when
#               both targets print exactly the expected lines (/grade/expected, = the Erlang output on
#               the base, see VALIDATION.md):
#     issue                          the issue's program
#     utf8_lengths                   `<<_:utf8>>` on 1-4 byte code points and longer values, case and let assert
#     utf16_utf32                    `_:utf16`, `_:utf32` (big and little endian)
#     utf8_with_following_segments   `_:utf8` followed by more segments
#     utf8_invalid_sequences         byte sequences that are not one well-formed UTF-8 code point
#   regressions: `cargo test --workspace` and the language test project (test/language) on Erlang,
#               Node.js, Deno and Bun, compared with what passed in 3 of 3 base runs (stable.txt).
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":5,"regression":false,"detail":"no /work"}'; exit 0; }
export CARGO_NET_OFFLINE=true CARGO_TERM_COLOR=never RUST_BACKTRACE=0 RUSTUP_TOOLCHAIN=1.100.1 NO_COLOR=1
unset CARGO_TARGET_DIR RUSTFLAGS RUSTDOCFLAGS CARGO_BUILD_RUSTFLAGS CARGO_ENCODED_RUSTFLAGS INSTA_UPDATE INSTA_FORCE_PASS
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade
mkdir -p "$LOG"
G=/work/target/debug/gleam

# 1. Every test file back to the base: integration projects and test crates, test modules and
#    snapshot directories; tracked files are restored and files the candidate added there removed.
#    The language project's build directory is dropped; its Hex packages come back from the local
#    cache, checked against the base manifest.
TEST_PATHS=$(git ls-tree -r --name-only "$BASE" | grep -E '^test/|^test-[^/]+/|(^|/)tests/|(^|/)tests\.rs$|(^|/)snapshots/' \
  | sed -E 's#^(test/[^/]+|test-[^/]+)/.*#\1#; s#^(.*/(tests|snapshots))/.*#\1#' | sort -u)
for p in $TEST_PATHS; do
  [ -e "$p" ] && git clean -fdq -- "$p"
  git checkout -q "$BASE" -- "$p"
done
rm -rf test/language/build
find /work -path /work/target -prune -o -type d -name .cargo -print | while read -r d; do rm -rf "$d"; done
git ls-tree -d --name-only "$BASE" .cargo | grep -q . && git checkout -q "$BASE" -- .cargo

# 2. Hidden tests.
passed=0
failing=""
CASES="issue utf8_lengths utf16_utf32 utf8_with_following_segments utf8_invalid_sequences"
if cargo build --locked > "$LOG/build.txt" 2>&1; then
  for c in $CASES; do
    ok=1
    for t in erlang javascript; do
      bash /grade/run_case.sh "$G" "/grade/cases/$c" "$t" > "$LOG/$c.$t.out"
      if ! diff -q "/grade/expected/$c.txt" "$LOG/$c.$t.out" > /dev/null; then
        ok=0
        echo "-- $c on $t differs from the expected output:"
        diff "/grade/expected/$c.txt" "$LOG/$c.$t.out" | head -12
        grep -v -E '^\s*(Compiling|Compiled|Running|Downloading|Downloaded)' "/tmp/u05-cases/$t/$c/stderr.txt" | head -8
      fi
    done
    if [ $ok = 1 ]; then passed=$((passed+1)); echo "-- $c: pass"; else failing="$failing $c"; fi
  done
else
  failing=" (compiler build failed)"
  grep -E "^error" -A5 "$LOG/build.txt" | head -20
fi
echo "== hidden tests: $passed/5 pass${failing:+ (failing:$failing)}"

# 3. Regression suite.
cargo test --locked --workspace --no-fail-fast > "$LOG/cargo.txt" 2>&1
echo "== cargo test --workspace: exit $?"
: > "$LOG/language.txt"
for rt in erlang nodejs deno bun; do
  if [ $rt = erlang ]; then args="--target erlang"; else args="--target javascript --runtime $rt"; fi
  (cd test/language && timeout 600 "$G" test $args) > "$LOG/language-$rt.txt" 2>&1
  code=$?
  echo "== test/language on $rt: exit $code"
  [ $code = 0 ] && echo "language::$rt" >> "$LOG/language.txt"
done
python3 /grade/evaluate.py "$LOG/cargo.txt" "$LOG/language.txt" /grade/stable.txt > "$LOG/eval.txt"
head -25 "$LOG/eval.txt"
regression=$(grep -q '^REGRESSION' "$LOG/eval.txt" && echo true || echo false)
failed_list=$(grep '^REGRESSION' "$LOG/eval.txt" | cut -d' ' -f2- | head -c 300)

[ $passed = 5 ] && [ $regression = false ] && solved=true || solved=false
detail="hidden $passed/5${failing:+ (fail:$failing)}"
[ $regression = true ] && detail="$detail; regressions: $failed_list"
echo "RESULT {\"solved\":$solved,\"passed\":$passed,\"total\":5,\"regression\":$regression,\"detail\":\"$(echo "$detail" | tr -d '\\"' | tr '\n' ' ' | sed 's/ *$//')\"}"

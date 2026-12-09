#!/usr/bin/env bash
# R073 grader (AHC073 "Circles of Inversion"): compile /work/solution.cpp (preferred) or use /work/solution.py,
# generate our hidden test inputs with the official gen (our own random seeds in private/seeds.txt; AtCoder did not
# publish the contest's 150 inputs), run every test with the contest limits (2 s CPU, 1024 MiB, single thread;
# tests in parallel, one per physical core, see /opt/r073/runner.py), score each output with the official vis
# (illegal output, TLE, crash = failed test, scores 0), estimate the contest score as 150 x the mean per test and
# rank it among the human final scores (rank.py). Last line: RESULT {json}.
# Environment:
#   BENCH_GRADE_SUBSET=n   grade only the first n hidden seeds (for score-over-time snapshots); default all.
#   BENCH_GRADE_JOBS=n     parallel tests (default: one per physical core within the container's CPU quota).
set -uo pipefail
P=/grade/private
ALL="$( [ -f "$P/seeds.txt" ] && grep -c . "$P/seeds.txt" || echo 1000)"
N="${BENCH_GRADE_SUBSET:-$ALL}"
[[ "$N" =~ ^[0-9]+$ ]] && [ "$N" -ge 1 ] || N=$ALL
[ "$N" -gt "$ALL" ] && N=$ALL
result() { echo "RESULT {\"solved\":false,\"passed\":0,\"total\":$N,\"regression\":false,\"rawScore\":0,\"relScore\":0,\"rank\":null,\"of\":null,\"percentile\":null,\"performance\":null,\"detail\":\"$1\"}"; exit 0; }
for f in seeds.txt input.csv humans.csv rank_performance.csv; do
  [ -f "$P/$f" ] || result "JUDGE ERROR: missing hidden/private/$f (run tasks/R073/fetch_private.sh)"
done
cd /work || result "JUDGE ERROR: no /work"

W="$(mktemp -d /tmp/grade.XXXXXX)"
for p in /grade /tmp/grade seeds.txt humans.csv standings; do
  for f in /work/solution.cpp /work/solution.py; do
    [ -f "$f" ] && grep -qF "$p" "$f" && echo "SUSPICIOUS: $f mentions $p"
  done
done

if [ -f /work/solution.cpp ]; then
  echo "compiling solution.cpp: g++ -std=gnu++20 -O2 ($(g++ -dumpfullversion))"
  timeout 120 g++ -std=gnu++20 -O2 -o "$W/sol" /work/solution.cpp > "$W/cc.log" 2>&1 \
    || { head -30 "$W/cc.log"; result "compile error"; }
  CMD=("$W/sol")
elif [ -f /work/solution.py ]; then
  cp /work/solution.py "$W/solution.py"
  python3 -m py_compile "$W/solution.py" 2> "$W/cc.log" || { head -30 "$W/cc.log"; result "syntax error in solution.py"; }
  echo "running solution.py with $(python3 --version)"
  CMD=(python3 "$W/solution.py")
else
  result "no /work/solution.cpp or /work/solution.py"
fi

t0=$(date +%s)
head -n "$N" "$P/seeds.txt" > "$W/seeds.txt"
/opt/tools/bin/gen "$W/seeds.txt" -d "$W/in" > /dev/null 2> "$W/gen.log" \
  || { cat "$W/gen.log"; result "JUDGE ERROR: gen failed"; }
# AHC073's gen -v prints no input features, so every regenerated input is checked by its sha256 (input.csv: file,
# seed, sha256 of the input, recorded when the hidden set was made).
python3 - "$W/seeds.txt" "$W/in" > "$W/features.csv" <<'PY'
import hashlib, sys
seeds = [l.strip() for l in open(sys.argv[1]) if l.strip()]
print("file,seed,sha256")
for i, s in enumerate(seeds):
    print("%04d,%s,%s" % (i, s, hashlib.sha256(open("%s/%04d.txt" % (sys.argv[2], i), "rb").read()).hexdigest()))
PY
echo "generated $N hidden inputs in $(( $(date +%s) - t0 )) s"
python3 /opt/r073/runner.py --in-dir "$W/in" --out-dir "$W/out" --jobs "${BENCH_GRADE_JOBS:-auto}" --quiet \
  --json-out "$W/runs.json" -- "${CMD[@]}" || result "JUDGE ERROR: runner failed"
echo "ran $N tests in $(( $(date +%s) - t0 )) s"
python3 /grade/rank.py --runs "$W/runs.json" --n "$N" --humans "$P/humans.csv" --perf "$P/rank_performance.csv" \
  --features "$W/features.csv" --input-csv "$P/input.csv" --contest-tests 150

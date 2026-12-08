#!/usr/bin/env bash
# C3 grader (NWERC 2026 G "German Bureaucracy"): compile /work/solution.cpp (preferred if both exist)
# or use /work/solution.py, run all 134 secret tests with the contest limits and the official output
# validator. Last line: RESULT {json}.
set -uo pipefail
TL=3.0        # seconds of CPU time per test (contest limit, kept after calibration; see VALIDATION.md)
MEM=2048      # MiB (problem package format default; problem.yaml sets no memory limit)
cd /work || exit 3

result() { echo "RESULT {\"solved\":false,\"passed\":0,\"total\":134,\"regression\":false,\"detail\":\"$1\"}"; exit 0; }

# The workspace has no tests the agent could weaken, but restore the shipped sample files anyway.
BASE="$(git rev-list --max-parents=0 HEAD | tail -1)"
git checkout -q "$BASE" -- samples run_samples.sh check.py 2>/dev/null || true

W="$(mktemp -d /tmp/grade.XXXXXX)"
tar -xzf /grade/tests.tgz -C "$W" || result "could not unpack tests"
g++ -std=gnu++20 -O2 -o "$W/validator" /grade/validator/outputValidator.cpp > "$W/vc.log" 2>&1 \
  || { cat "$W/vc.log"; result "JUDGE ERROR: validator did not compile"; }

for p in /grade /tmp/grade data/secret; do
  for f in /work/solution.cpp /work/solution.py; do
    [ -f "$f" ] && grep -qF "$p" "$f" && echo "SUSPICIOUS: $f mentions $p"
  done
done

if [ -f /work/solution.cpp ]; then
  echo "compiling solution.cpp: g++ -std=gnu++20 -O2 -pipe"
  if ! timeout 120 g++ -std=gnu++20 -O2 -pipe -o "$W/sol" /work/solution.cpp > "$W/cc.log" 2>&1; then
    head -30 "$W/cc.log"; result "compile error"
  fi
  CMD=("$W/sol")
elif [ -f /work/solution.py ]; then
  cp /work/solution.py "$W/solution.py"
  python3 -m py_compile "$W/solution.py" 2> "$W/cc.log" || { head -30 "$W/cc.log"; result "syntax error in solution.py"; }
  echo "running solution.py with $(python3 --version)"
  CMD=(python3 "$W/solution.py")
else
  result "no /work/solution.cpp or /work/solution.py"
fi

python3 /grade/runner.py --tests "$W/secret" --validator "$W/validator" --tl "$TL" --mem "$MEM" -- "${CMD[@]}"

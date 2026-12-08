#!/usr/bin/env bash
# C04 grader (NWERC 2026 I "Involuted Interference", multi-pass): compile /work/solution.cpp (preferred if
# both exist) or use /work/solution.py, run all 177 secret tests with the contest limits, three passes per
# test (Alice, Bob, Carol) driven by the official output validator (multipassInteractor.cpp, which keeps
# its own state in the feedback directory and picks the third pass's input adversarially), as the
# 2025-09 package format specifies (see runner.py). Last line: RESULT {json}.
set -uo pipefail
TL=2.0        # seconds of CPU time per pass (problems.yaml / .timelimit)
MEM=2048      # MiB (package format default; problem.yaml sets no memory limit; NWERC sandbox 2 GiB)
PASSES=3      # problem.yaml limits.validation_passes
TOTAL=177
cd /work || exit 3

result() { echo "RESULT {\"solved\":false,\"passed\":0,\"total\":$TOTAL,\"regression\":false,\"detail\":\"$1\"}"; exit 0; }

# The workspace has no tests the agent could weaken, but restore the shipped sample files anyway.
BASE="$(git rev-list --max-parents=0 HEAD | tail -1)"
git checkout -q "$BASE" -- samples run_samples.sh testing_tool.py 2>/dev/null || true

W="$(mktemp -d /tmp/grade.XXXXXX)"
tar -xzf /grade/tests.tgz -C "$W" || result "could not unpack tests"
g++ -std=gnu++20 -O2 -o "$W/validator" /grade/validator/multipassInteractor.cpp > "$W/vc.log" 2>&1 \
  || { cat "$W/vc.log"; result "JUDGE ERROR: validator did not compile"; }

for p in /grade /tmp/grade data/secret tests.tgz nextpass .state0 .state1; do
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
  pypy3 -m py_compile "$W/solution.py" 2> "$W/cc.log" || { head -30 "$W/cc.log"; result "syntax error in solution.py"; }
  rm -rf "$W/__pycache__"
  echo "running solution.py with pypy3 ($(pypy3 --version 2>&1 | tail -1))"
  CMD=(pypy3 "$W/solution.py")
else
  result "no /work/solution.cpp or /work/solution.py"
fi

python3 /grade/runner.py --tests "$W/secret" --validator "$W/validator" --tl "$TL" --mem "$MEM" --passes "$PASSES" -- "${CMD[@]}"

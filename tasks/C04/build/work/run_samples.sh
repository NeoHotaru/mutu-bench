#!/usr/bin/env bash
# Compiles /work/solution.cpp (C++20, g++ -O2) or uses /work/solution.py (PyPy 3, the Python of the
# contest judge) and runs all three passes of every sample through the problem's testing tool
# (testing_tool.py, from the contest), once per seed (the seed picks the offsets of the third pass's
# input). If both files exist, solution.cpp is used (as in the final judging). Exit 0 only if every
# run succeeds.
#   bash run_samples.sh
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
SEEDS="42 43 44 45 46"

if [ -f /work/solution.cpp ]; then
  echo "compiling: g++ -std=gnu++20 -O2 -pipe -o solution /work/solution.cpp"
  g++ -std=gnu++20 -O2 -pipe -o "$TMP/solution" /work/solution.cpp || { echo "COMPILE ERROR"; exit 1; }
  RUN=("$TMP/solution")
elif [ -f /work/solution.py ]; then
  cp /work/solution.py "$TMP/solution.py"
  RUN=(pypy3 "$TMP/solution.py")
else
  echo "no /work/solution.cpp or /work/solution.py yet"; exit 1
fi

pass=0; total=0
for in in "$HERE"/samples/*.in; do
  name="$(basename "$in" .in)"
  for seed in $SEEDS; do
    total=$((total + 1))
    if out="$(cd "$TMP" && timeout 30 python3 "$HERE/testing_tool.py" -f "$in" --seed "$seed" "${RUN[@]}" 2>&1)" \
       && echo "$out" | grep -q '^Accepted\.$'; then
      echo "sample $name, seed $seed: OK"; pass=$((pass + 1))
    else
      echo "sample $name, seed $seed: FAILED"; echo "$out" | tail -8 | sed 's/^/    /'
    fi
  done
done
echo "$pass/$total sample runs passed"
[ "$pass" = "$total" ]

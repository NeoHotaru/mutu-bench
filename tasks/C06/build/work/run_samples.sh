#!/usr/bin/env bash
# Compiles /work/solution.cpp (C++20, g++ -O2) or uses /work/solution.py (PyPy 3, the Python of the contest judge) and runs both passes
# of every sample through the problem's testing tool (testing_tool.py, from the contest). If both files
# exist, solution.cpp is used (as in the final judging). Exit 0 only if every sample succeeds.
#   bash run_samples.sh
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [ -f /work/solution.cpp ]; then
  echo "compiling: g++ -std=gnu++20 -O2 -pipe -o solution /work/solution.cpp"
  g++ -std=gnu++20 -O2 -pipe -o "$TMP/solution" /work/solution.cpp || { echo "COMPILE ERROR"; exit 1; }
  RUN=("$TMP/solution")
elif [ -f /work/solution.py ]; then
  RUN=(pypy3 /work/solution.py)
else
  echo "no /work/solution.cpp or /work/solution.py yet"; exit 1
fi

pass=0; total=0
for in in "$HERE"/samples/*.in; do
  name="$(basename "$in" .in)"; total=$((total + 1))
  if out="$(cd "$TMP" && timeout 30 python3 "$HERE/testing_tool.py" -f "$in" "${RUN[@]}" 2>&1)" \
     && echo "$out" | grep -q '^Success\.$'; then
    echo "sample $name: OK"; pass=$((pass + 1))
  else
    echo "sample $name: FAILED"; echo "$out" | tail -8 | sed 's/^/    /'
  fi
done
echo "$pass/$total samples passed"
[ "$pass" = "$total" ]

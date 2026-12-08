#!/usr/bin/env bash
# Compiles /work/solution.cpp (C++20, g++ -O2) or uses /work/solution.py (PyPy 3, the Python of the contest judge) and checks it on
# the sample tests with check.py. If both files exist, solution.cpp is used (as in the final judging).
# Exit 0 only if every sample is answered correctly.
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
  start=$(date +%s%N)
  if ! timeout 10 "${RUN[@]}" < "$in" > "$TMP/$name.out" 2> "$TMP/$name.err"; then
    echo "sample $name: RUN ERROR or TIMEOUT"; head -5 "$TMP/$name.err"; continue
  fi
  ms=$(( ($(date +%s%N) - start) / 1000000 ))
  if verdict="$(python3 "$HERE/check.py" "$in" "$TMP/$name.out" "${in%.in}.ans")"; then
    echo "sample $name: OK (${ms} ms)"; pass=$((pass + 1))
  else
    echo "sample $name: $verdict"
  fi
done
echo "$pass/$total samples passed"
[ "$pass" = "$total" ]

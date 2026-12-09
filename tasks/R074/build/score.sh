#!/usr/bin/env bash
# Local scorer for AHC074 (Layered Barcode Display, interactive).
#   bash /work/score.sh FROM TO
# Compiles /work/solution.cpp (g++ -std=gnu++20 -O2), or uses /work/solution.py if there is no .cpp, runs it against
# the official tester on seeds FROM..TO with the contest limits (2 s CPU of the solution itself, 1024 MiB, single
# thread; several tests in parallel, one per physical core). Inputs for seeds 0..99 come from /opt/tools/in (the same
# files as /work/in); other seeds are generated with the official gen. Outputs go to /work/out/.
# Prints one line per seed (absolute score 2KE+T: lower is better), the failures and the mean absolute score per test
# (a failed test counts 4KR = 786432, as in the hidden grading); the last line is `SCORE {json}`. Exit 0 only if
# every test produced a valid output.
# Environment: R074_JOBS=N overrides the number of parallel tests.
set -uo pipefail
FROM="${1:-0}"; TO="${2:-$FROM}"
[[ "$FROM" =~ ^[0-9]+$ && "$TO" =~ ^[0-9]+$ ]] && [ "$FROM" -le "$TO" ] \
  || { echo "usage: bash /work/score.sh FROM TO   (seeds, FROM <= TO)"; exit 2; }
SOL_DIR="${R074_SOL_DIR:-/work}"
OUT="$SOL_DIR/out"
TMP="$(mktemp -d /tmp/score.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT" "$TMP/in"

if [ -f "$SOL_DIR/solution.cpp" ]; then
  echo "compiling solution.cpp: g++ -std=gnu++20 -O2"
  g++ -std=gnu++20 -O2 -o "$TMP/sol" "$SOL_DIR/solution.cpp" 2> "$TMP/cc.log" \
    || { head -40 "$TMP/cc.log"; echo "compile error"; echo 'SCORE {"error":"compile error"}'; exit 1; }
  CMD=("$TMP/sol")
elif [ -f "$SOL_DIR/solution.py" ]; then
  cp "$SOL_DIR/solution.py" "$TMP/solution.py"
  python3 -m py_compile "$TMP/solution.py" 2> "$TMP/cc.log" \
    || { head -40 "$TMP/cc.log"; echo 'SCORE {"error":"syntax error"}'; exit 1; }
  echo "running solution.py with $(python3 --version)"
  CMD=(python3 "$TMP/solution.py")
else
  echo "no $SOL_DIR/solution.cpp or $SOL_DIR/solution.py"; echo 'SCORE {"error":"no solution"}'; exit 1
fi

# Inputs, named by seed (zero-padded to 4 digits like the official files).
names=(); gen_seeds=()
for ((s = FROM; s <= TO; s++)); do
  n="$(printf '%04d' "$s")"; names+=("$n")
  if [ -f "/opt/tools/in/$n.txt" ]; then cp "/opt/tools/in/$n.txt" "$TMP/in/$n.txt"; else gen_seeds+=("$s"); fi
done
if [ ${#gen_seeds[@]} -gt 0 ]; then
  printf '%s\n' "${gen_seeds[@]}" > "$TMP/seeds.txt"
  gen "$TMP/seeds.txt" -d "$TMP/gen" > /dev/null 2>&1 || { echo "gen failed"; exit 1; }
  i=0
  for s in "${gen_seeds[@]}"; do mv "$TMP/gen/$(printf '%04d' "$i").txt" "$TMP/in/$(printf '%04d' "$s").txt"; i=$((i + 1)); done
fi

python3 /opt/r074/runner.py --in-dir "$TMP/in" --out-dir "$OUT" --names "$(IFS=,; echo "${names[*]}")" \
  --json-out "$TMP/r.json" -- "${CMD[@]}" > "$TMP/run.log" || { cat "$TMP/run.log"; echo "runner failed"; exit 1; }
python3 - "$TMP/r.json" "$FROM" "$TO" <<'PY'
import json, sys
WORST = 4 * 192 * 1024
d = json.load(open(sys.argv[1])); rows = sorted(d["rows"], key=lambda r: int(r["name"])); s = d["summary"]
for r in rows:
    if r["status"] == "OK":
        print("seed %5d  score %9d  cpu %.2fs" % (int(r["name"]), r["score"], r["cpu"]))
    else:
        print("seed %5d  %-3s  cpu %.2fs  %s" % (int(r["name"]), r["status"], r["cpu"], r["msg"]))
fails = [int(r["name"]) for r in rows if r["status"] != "OK"]
print("tests %d, valid %d, failed %d%s" % (s["tests"], s["valid"], s["failed"],
      (" (seeds %s)" % " ".join(map(str, fails))) if fails else ""))
mean = round(sum(r["score"] if r["status"] == "OK" else WORST for r in rows) / len(rows), 2)
print("mean absolute score per test (failed tests count %d): %s (lower is better); max cpu %.2fs; %d in parallel; "
      "%.1f s" % (WORST, mean, s["maxCpu"], s["jobs"], s["seconds"]))
print("SCORE " + json.dumps({"from": int(sys.argv[2]), "to": int(sys.argv[3]), "tests": s["tests"],
      "failed": s["failed"], "mean": mean, "maxCpu": s["maxCpu"]}, separators=(",", ":")))
sys.exit(1 if fails else 0)
PY

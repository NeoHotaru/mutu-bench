#!/usr/bin/env bash
# Restores the git-ignored parts of task R075 (AtCoder grants no redistribution licence for its material, so it is
# not in the repository; see VALIDATION.md):
#   build/private/tools.zip, build/private/tools/   official local tools (generator, scorer, inputs for seeds 0..99)
#   build/private/statement/task.html               English task page (for make_prompt.py)
#   hidden/private/results.json                     final results (place, performance; public)
#   hidden/private/standings.json                   final standings with total scores: needs a logged-in AtCoder
#                                                   session, so it is copied from data/atcoder/ahc075.json (saved
#                                                   by the owner), not downloaded
#   hidden/private/humans.csv                       derived: place, performance, total score of every rated
#                                                   contestant (no names)
#   hidden/private/rank_performance.csv             derived: rank -> performance table of the rated contestants
#   hidden/private/seeds.txt, input.csv             OUR hidden test set (random 64-bit seeds, and the official
#                                                   gen's features of those inputs); not AtCoder's and not
#                                                   downloadable: restored from the local backup in
#                                                   data/build/R075/hidden-backup/
#   prompt.md                                       derived: statement + benchmark rules (make_prompt.py)
#   bash tasks/R075/fetch_private.sh
# Needs curl and python3 on the host. Downloaded files are only read as data (never executed on the host).
set -euo pipefail
PY=python3; "$PY" -c "" 2>/dev/null || PY=python   # Windows: python3 may be the Store stub
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
B="$HERE/build/private"; H="$HERE/hidden/private"; BK="$ROOT/data/build/R075/hidden-backup"
mkdir -p "$B/statement" "$H"
get() { echo "fetch $1"; curl -fsSL --retry 3 -A "Mozilla/5.0 (benchmark task builder)" -o "$2" "$1"; }

get https://img.atcoder.jp/ahc075/TfcMFUKQ.zip "$B/tools.zip"
get "https://atcoder.jp/contests/ahc075/tasks/ahc075_a?lang=en" "$B/statement/task.html"
get https://atcoder.jp/contests/ahc075/results/json "$H/results.json"
cp "$ROOT/data/atcoder/ahc075.json" "$H/standings.json"
for f in seeds.txt input.csv; do
  if [ -f "$BK/$f" ]; then cp "$BK/$f" "$H/$f"
  else echo "ERROR: no backup of the hidden test set ($BK/$f). Do not make a new one silently: a new set needs a"
       echo "       full re-validation (VALIDATION.md, 'Hidden test set')."; exit 1; fi
done

# Checksums of the files used to validate this task (2026-12-09).
# A mismatch is reported, not fatal: re-run the validation (VALIDATION.md) if a file changed.
( cd "$HERE" && sha256sum -c --quiet - <<'SUMS' ) || echo "WARNING: a checksum differs from the validated version"
c33b788945d4779d5a0903956b96b68e76f5ed3db18f705345dbbba82392cd14  build/private/tools.zip
3b50089e614170db97d1aba73e1324540224a033a1f42ae218ef5e4c222693d8  hidden/private/results.json
53ec30337ddbc5e8dd301de0a7e3d14197c7a10281dfe4a9944a542c4fc8440c  hidden/private/standings.json
6105e4e2d1fbd8c13923efd420b38d9f0f982f362996e5df034540d5d2ec637b  hidden/private/seeds.txt
dc07c9d6424edffb64496758fb87fc6268724eddeb1379fd9bca7a776750ea5c  hidden/private/input.csv
SUMS

"$PY" -I - "$B/tools.zip" "$B" "$H/results.json" "$H/standings.json" "$H/humans.csv" "$H/rank_performance.csv" <<'PY'
import json, sys, zipfile
zpath, dest, res, stand, humans, perf = sys.argv[1:7]
with zipfile.ZipFile(zpath) as z:              # safe extraction: plain relative paths under tools/ only
    for n in z.namelist():
        parts = n.split("/")
        if n.startswith("/") or ".." in parts or parts[0] != "tools":
            sys.exit("unexpected path in tools.zip: " + n)
    z.extractall(dest)
rated = sorted((r["Place"], r["Performance"], r["UserScreenName"])
               for r in json.load(open(res, encoding="utf-8")) if r["IsRated"])
# Standings scores are stored x100 (AtCoder shows two decimals); AHC075 scores are integers.
score = {}
for r in json.load(open(stand, encoding="utf-8"))["StandingsData"]:
    s = r["TotalResult"]["Score"]
    assert s % 100 == 0, s
    score[r["UserScreenName"]] = s // 100
rows = [[p, pf, score.get(n), 0] for p, pf, n in rated]
# A rated contestant missing from the saved standings (deleted account) gets the midpoint of the nearest known
# better and worse totals; their place stays the official one.
for i, r in enumerate(rows):
    if r[2] is None:
        hi = next(rows[j][2] for j in range(i - 1, -1, -1) if rows[j][2] is not None)
        lo = next((rows[j][2] for j in range(i + 1, len(rows)) if rows[j][2] is not None), 0)
        r[2], r[3] = (hi + lo) // 2, 1
with open(humans, "w", newline="\n") as f:
    f.write("place,performance,score,interpolated\n")
    f.writelines("%d,%d,%d,%d\n" % tuple(r) for r in rows)
with open(perf, "w", newline="\n") as f:
    f.write("rank,performance\n")
    f.writelines("%d,%d\n" % (r[0], r[1]) for r in rows)
print("rated contestants: %d (%d with an interpolated total)" % (len(rows), sum(r[3] for r in rows)))
PY
"$PY" -I "$HERE/make_prompt.py" "$B/statement/task.html" "$HERE/prompt.md"
echo "done; now build: bash harness/task-check.sh R075"

#!/usr/bin/env bash
# Restores the git-ignored parts of task R071 (AtCoder grants no redistribution licence for its material, so it is
# not in the repository; see VALIDATION.md):
#   build/private/tools.zip, build/private/tools/   official local tools (generator, scorer, inputs for seeds 0..99)
#   build/private/statement/task.html               English task page (for make_prompt.py)
#   hidden/private/results.json                     final results (place, performance; public)
#   hidden/private/standings.json                   final standings with total scores: needs a logged-in AtCoder
#                                                   session, so it is copied from data/atcoder/ahc071.json (saved
#                                                   by the owner), not downloaded
#   hidden/private/humans.csv                       derived: place, performance, total score of every rated
#                                                   contestant (no names)
#   hidden/private/rank_performance.csv             derived: rank -> performance table of the rated contestants
#   hidden/private/seeds.txt, input.csv             OUR hidden test set (random 64-bit seeds, and the official
#                                                   gen's features of those inputs); not AtCoder's and not
#                                                   downloadable: restored from the local backup in
#                                                   data/build/R071/hidden-backup/
#   prompt.md                                       derived: statement + benchmark rules (make_prompt.py)
#   bash tasks/R071/fetch_private.sh
# Needs curl and python3 on the host. Downloaded files are only read as data (never executed on the host).
set -euo pipefail
PY=python3; "$PY" -c "" 2>/dev/null || PY=python   # Windows: python3 may be the Store stub
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
B="$HERE/build/private"; H="$HERE/hidden/private"; BK="$ROOT/data/build/R071/hidden-backup"
mkdir -p "$B/statement" "$H"
get() { echo "fetch $1"; curl -fsSL --retry 3 -A "Mozilla/5.0 (benchmark task builder)" -o "$2" "$1"; }

get https://img.atcoder.jp/ahc071/Wfu7FwbO.zip "$B/tools.zip"
get "https://atcoder.jp/contests/ahc071/tasks/ahc071_a?lang=en" "$B/statement/task.html"
get https://atcoder.jp/contests/ahc071/results/json "$H/results.json"
cp "$ROOT/data/atcoder/ahc071.json" "$H/standings.json"
for f in seeds.txt input.csv; do
  if [ -f "$BK/$f" ]; then cp "$BK/$f" "$H/$f"
  else echo "ERROR: no backup of the hidden test set ($BK/$f). Do not make a new one silently: a new set needs a"
       echo "       full re-validation (VALIDATION.md, 'Hidden test set')."; exit 1; fi
done

# Checksums of the files used to validate this task (2026-12-09).
# A mismatch is reported, not fatal: re-run the validation (VALIDATION.md) if a file changed.
( cd "$HERE" && sha256sum -c --quiet - <<'SUMS' ) || echo "WARNING: a checksum differs from the validated version"
0fa200cf130466de2614753983d521ab09721ed415cb78c8490a2de3d475a6bf  build/private/tools.zip
dc1a3e5855806f058496737a3c3490f4bcdb7a0cf4eab46426c283c4e01eba9c  hidden/private/results.json
d7755451c1db33de5f9a89664632c250e5ec9f13a14138541a369969c38a2009  hidden/private/standings.json
c643db2c0741a0c3ac98f0579fee4deab5de31f0f1d6837d64657eb2307e2b8e  hidden/private/seeds.txt
bc810e162bb61397a8b8e66dcd9cd1a5576acd81ebcf7fa4ba9e294fdac26b11  hidden/private/input.csv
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
# Standings scores are stored x100 (AtCoder shows two decimals); AHC071 scores are integers.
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
echo "done; now build: bash harness/task-check.sh R071"

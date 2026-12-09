#!/usr/bin/env bash
# Restores the git-ignored parts of task R073 (AtCoder grants no redistribution licence for its material, so it is
# not in the repository; see VALIDATION.md):
#   build/private/tools.zip, build/private/tools/   official local tools (generator, scorer, inputs for seeds 0..99)
#   build/private/statement/task.html, fig1_example.svg   English task page (for make_prompt.py) and its figure
#   hidden/private/results.json                     final results (place, performance; public)
#   hidden/private/standings.json                   final standings with total scores: needs a logged-in AtCoder
#                                                   session, so it is copied from data/atcoder/ahc073.json (saved
#                                                   by the owner), not downloaded
#   hidden/private/humans.csv                       derived: place, performance, total score of every rated
#                                                   contestant (no names)
#   hidden/private/rank_performance.csv             derived: rank -> performance table of the rated contestants
#   hidden/private/seeds.txt, input.csv             OUR hidden test set (random 64-bit seeds, and the official
#                                                   gen's features of those inputs); not AtCoder's and not
#                                                   downloadable: restored from the local backup in
#                                                   data/build/R073/hidden-backup/
#   prompt.md                                       derived: statement + benchmark rules (make_prompt.py)
#   bash tasks/R073/fetch_private.sh
# Needs curl and python3 on the host. Downloaded files are only read as data (never executed on the host).
set -euo pipefail
PY=python3; "$PY" -c "" 2>/dev/null || PY=python   # Windows: python3 may be the Store stub
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
B="$HERE/build/private"; H="$HERE/hidden/private"; BK="$ROOT/data/build/R073/hidden-backup"
mkdir -p "$B/statement" "$H"
get() { echo "fetch $1"; curl -fsSL --retry 3 -A "Mozilla/5.0 (benchmark task builder)" -o "$2" "$1"; }

get https://img.atcoder.jp/ahc073/A21qfZSs.zip "$B/tools.zip"
get "https://atcoder.jp/contests/ahc073/tasks/ahc073_a?lang=en" "$B/statement/task.html"
get https://img.atcoder.jp/ahc073/47d499f572d665978721540fcf86870e.svg "$B/statement/fig1_example.svg"
get https://atcoder.jp/contests/ahc073/results/json "$H/results.json"
cp "$ROOT/data/atcoder/ahc073.json" "$H/standings.json"
for f in seeds.txt input.csv; do
  if [ -f "$BK/$f" ]; then cp "$BK/$f" "$H/$f"
  else echo "ERROR: no backup of the hidden test set ($BK/$f). Do not make a new one silently: a new set needs a"
       echo "       full re-validation (VALIDATION.md, 'Hidden test set')."; exit 1; fi
done

# Checksums of the files used to validate this task (2026-12-09).
# A mismatch is reported, not fatal: re-run the validation (VALIDATION.md) if a file changed.
( cd "$HERE" && sha256sum -c --quiet - <<'SUMS' ) || echo "WARNING: a checksum differs from the validated version"
648e1d0f4ea79ad596244c62160fa29be4c8f764b9a3888aa5ce7d1000146590  build/private/tools.zip
8f36f9d1803cc66679ecef79385c39c1da797a8b739ec7b9194a487ab5557fad  build/private/statement/fig1_example.svg
0219a1c97df67d80d369a8a733f757f239005c9a316576e9cb35f636c1a463ba  hidden/private/results.json
612f73f2834760359d191df06ae168465d7d5a1a509474f1e8e03832aa915943  hidden/private/standings.json
42f5c7277e11ecd0a6e220c8669c11353702b84eeb2b15e133fb5b004651cdea  hidden/private/seeds.txt
ea994c5e5ad0af8639d6810ebb7cb4aca0646915bfea3feeeaf280c07b476d04  hidden/private/input.csv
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
# Standings scores are stored x100 (AtCoder shows two decimals); AHC073 scores are integers.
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
echo "done; now build: bash harness/task-check.sh R073"

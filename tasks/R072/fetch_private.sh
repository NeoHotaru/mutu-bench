#!/usr/bin/env bash
# Restores the git-ignored, AtCoder-owned parts of task R072 from their public AtCoder URLs (AtCoder grants no
# redistribution licence, so they are not in the repository; see VALIDATION.md):
#   build/private/tools.zip, build/private/tools/   official local tools (generator, scorer, inputs for seeds 0..99)
#   build/private/statement/                        English task page and its two figures (for make_prompt.py)
#   hidden/private/seeds.txt                        the 2000 official system-test seeds
#   hidden/private/result.csv, input.csv            every contestant's raw score per system test, input features
#   hidden/private/results.json                     final standings (rank, performance)
#   hidden/private/rank_performance.csv             derived: rank -> performance table of the rated contestants
#   prompt.md                                       derived: statement + benchmark rules (make_prompt.py)
#   bash tasks/R072/fetch_private.sh
# Needs curl and python3 on the host. Downloaded files are only read as data (never executed on the host).
set -euo pipefail
PY=python3; "$PY" -c "" 2>/dev/null || PY=python   # Windows: python3 may be the Store stub
HERE="$(cd "$(dirname "$0")" && pwd)"
B="$HERE/build/private"; H="$HERE/hidden/private"
mkdir -p "$B/statement" "$H"
get() { echo "fetch $1"; curl -fsSL --retry 3 -A "Mozilla/5.0 (benchmark task builder)" -o "$2" "$1"; }

get https://img.atcoder.jp/ahc072/BrsBAXF2.zip "$B/tools.zip"
get "https://atcoder.jp/contests/ahc072/tasks/ahc072_a?lang=en" "$B/statement/task.html"
get https://img.atcoder.jp/ahc072/01243b315848982db7a2c11fa55861d5.gif "$B/statement/fig1_towers.gif"
get https://img.atcoder.jp/ahc072/522fd2a8782ab8cdbcb00056f2fcbc23.gif "$B/statement/fig2_return_home.gif"
get https://img.atcoder.jp/ahc072/seeds.txt "$H/seeds.txt"
get https://img.atcoder.jp/ahc_standings/ahc072/result.csv "$H/result.csv"
get https://img.atcoder.jp/ahc_standings/ahc072/input.csv "$H/input.csv"
get https://atcoder.jp/contests/ahc072/results/json "$H/results.json"

# Checksums of the files used to validate this task (2026-12-08). seeds.txt is also printed in the statement.
# A mismatch is reported, not fatal: re-run the validation (VALIDATION.md) if AtCoder changed a file.
( cd "$HERE" && sha256sum -c --quiet - <<'SUMS' ) || echo "WARNING: a checksum differs from the validated version"
f0a36b87eb9b6291efe91434c9916a66156106ed04e56a9e25350fa73c393912  build/private/tools.zip
67cf8463e118af25951c5e583a5b41607e58143174ac6aa6ca8477285fa70323  hidden/private/seeds.txt
a67a32d6e01197c53bee4b616c21c77f978c03005b1071ec03bf10bff1705a6d  hidden/private/result.csv
ddba4faf734b71fe1b58bc35696fdeb51af863ff7bf0938406f972d63bc25770  hidden/private/input.csv
SUMS

"$PY" -I - "$B/tools.zip" "$B" "$H/results.json" "$H/rank_performance.csv" <<'PY'
import json, os, sys, zipfile
zpath, dest, res, perf = sys.argv[1:5]
with zipfile.ZipFile(zpath) as z:              # safe extraction: plain relative paths under tools/ only
    for n in z.namelist():
        parts = n.split("/")
        if n.startswith("/") or ".." in parts or parts[0] != "tools":
            sys.exit("unexpected path in tools.zip: " + n)
    z.extractall(dest)
rows = sorted((r["Place"], r["Performance"]) for r in json.load(open(res, encoding="utf-8")) if r["IsRated"])
with open(perf, "w", newline="\n") as f:
    f.write("rank,performance\n")
    f.writelines("%d,%d\n" % r for r in rows)
print("rated contestants:", len(rows))
PY
"$PY" -I "$HERE/make_prompt.py" "$B/statement/task.html" "$HERE/prompt.md"
echo "done; now build: bash harness/task-check.sh R072"

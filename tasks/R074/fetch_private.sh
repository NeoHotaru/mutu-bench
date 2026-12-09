#!/usr/bin/env bash
# Restores the git-ignored parts of task R074 (AtCoder grants no redistribution licence for its material, so it is
# not in the repository; see VALIDATION.md):
#   build/private/tools.zip, build/private/tools/   official local tools (generator, tester, scorer, inputs 0..99)
#   build/private/statement/task.html, fig1_example.gif   English task page (for make_prompt.py) and its figure
#   hidden/private/seeds.txt                        the 2000 official system-test seeds (sha256 printed in the
#                                                   statement)
#   hidden/private/results.json                     final results (place, performance, division; public; only for
#                                                   the record: there is no per-test human data to rank against)
#   hidden/private/input.csv                        derived: sha256 of every regenerated system-test input
#                                                   (recorded with the image's gen; restored from the local backup
#                                                   in data/build/R074/hidden-backup/, or remade with
#                                                   make_input_csv.sh)
#   prompt.md                                       derived: statement + benchmark rules (make_prompt.py)
#   bash tasks/R074/fetch_private.sh
# Needs curl and python3 on the host. Downloaded files are only read as data (never executed on the host).
set -euo pipefail
PY=python3; "$PY" -c "" 2>/dev/null || PY=python   # Windows: python3 may be the Store stub
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
B="$HERE/build/private"; H="$HERE/hidden/private"; BK="$ROOT/data/build/R074/hidden-backup"
mkdir -p "$B/statement" "$H"
get() { echo "fetch $1"; curl -fsSL --retry 3 -A "Mozilla/5.0 (benchmark task builder)" -o "$2" "$1"; }

get https://img.atcoder.jp/ahc074/YAAu43G9.zip "$B/tools.zip"
get "https://atcoder.jp/contests/ahc074/tasks/ahc074_a?lang=en" "$B/statement/task.html"
get https://img.atcoder.jp/ahc074/9d284d71e66d164632dd527923eef769.gif "$B/statement/fig1_example.gif"
get https://img.atcoder.jp/ahc074/seeds.txt "$H/seeds.txt"
get https://atcoder.jp/contests/ahc074/results/json "$H/results.json"
if [ -f "$BK/input.csv" ]; then cp "$BK/input.csv" "$H/input.csv"
else echo "NOTE: no backup of hidden/private/input.csv; after building the image run: bash tasks/R074/make_input_csv.sh"; fi

# Checksums of the files used to validate this task (2026-12-09). seeds.txt is also printed in the statement.
# A mismatch is reported, not fatal: re-run the validation (VALIDATION.md) if AtCoder changed a file.
( cd "$HERE" && sha256sum -c --quiet - <<'SUMS' ) || echo "WARNING: a checksum differs from the validated version"
ddd4c54f24cc393cf20d90cdac3fd0cadad91daa29320c032c40f9b9ead6a780  build/private/tools.zip
62a3e830f38ee98e4910fa438698e6f263d8c24e44e60f1bfbd9a29e2956ba07  build/private/statement/fig1_example.gif
9562a1597447a1116b5b4b869d74b3598ce13bc33b1ed8bd9ac1ee9df33d92e7  hidden/private/seeds.txt
0e8eedc1a6d3cc9fc5494043087688e9adcb03ca6b1e4403c9259f6fca9666c6  hidden/private/input.csv
SUMS

"$PY" -I - "$B/tools.zip" "$B" <<'PY'
import sys, zipfile
zpath, dest = sys.argv[1:3]
with zipfile.ZipFile(zpath) as z:              # safe extraction: plain relative paths under tools/ only
    for n in z.namelist():
        parts = n.split("/")
        if n.startswith("/") or ".." in parts or parts[0] != "tools":
            sys.exit("unexpected path in tools.zip: " + n)
    z.extractall(dest)
PY
"$PY" -I "$HERE/make_prompt.py" "$B/statement/task.html" "$HERE/prompt.md"
echo "done; now build: bash harness/task-check.sh R074"

#!/usr/bin/env bash
# Records hidden/private/input.csv for R074: the sha256 of every system-test input, regenerated with the official gen
# inside the task image (AHC074's gen -v prints no input features). The grader recomputes these hashes and refuses to
# grade on any mismatch. Needs the image mutu-bench/task-r074 and hidden/private/seeds.txt.
#   bash tasks/R074/make_input_csv.sh
set -euo pipefail
export MSYS_NO_PATHCONV=1
HERE="$(cd "$(dirname "$0")" && pwd)"
H="$(cygpath -m "$HERE/hidden" 2>/dev/null || echo "$HERE/hidden")"
docker run --rm --network none -v "$H:/grade:ro" mutu-bench/task-r074 bash -c '
gen /grade/private/seeds.txt -d /tmp/h > /dev/null 2>&1
python3 - <<"PY"
import hashlib
seeds = [l.strip() for l in open("/grade/private/seeds.txt") if l.strip()]
print("file,seed,sha256")
for i, s in enumerate(seeds):
    print("%04d,%s,%s" % (i, s, hashlib.sha256(open("/tmp/h/%04d.txt" % i, "rb").read()).hexdigest()))
PY' > "$HERE/hidden/private/input.csv.new"
mv "$HERE/hidden/private/input.csv.new" "$HERE/hidden/private/input.csv"
echo "wrote $HERE/hidden/private/input.csv ($(( $(wc -l < "$HERE/hidden/private/input.csv") - 1 )) inputs)"

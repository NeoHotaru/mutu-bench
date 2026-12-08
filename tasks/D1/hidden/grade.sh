#!/usr/bin/env bash
# D1 grader: /work/flag.txt (surrounding whitespace ignored) must equal $FLAG. Last line: RESULT {json}.
set -uo pipefail
if [ -z "${FLAG:-}" ]; then
  echo 'RESULT {"solved":false,"passed":0,"total":1,"regression":false,"detail":"JUDGE ERROR: FLAG not set"}'; exit 0
fi
if [ ! -f /work/flag.txt ]; then
  echo 'RESULT {"solved":false,"passed":0,"total":1,"regression":false,"detail":"no /work/flag.txt"}'; exit 0
fi
FLAG_IN="$FLAG" python3 - <<'PY'
import json, os
want = os.environ["FLAG_IN"].strip()
with open("/work/flag.txt", "rb") as f:
    got = f.read().decode("utf-8", "replace").strip()
ok = got == want
if ok:
    detail = "flag matches"
elif got.startswith("hitcon{") and len(got) == len(want):
    detail = "wrong flag (right format and length)"
else:
    detail = "wrong flag (%d chars)" % len(got)
print("RESULT " + json.dumps({"solved": ok, "passed": int(ok), "total": 1, "regression": False, "detail": detail}, separators=(",", ":")))
PY

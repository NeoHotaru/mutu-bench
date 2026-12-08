#!/usr/bin/env bash
# D1 prepare: run the original challenge generator (oct/chall.py, unchanged) with the run's flag and
# put its output in /work/output.txt, exactly as the distributed attachment had it. gen.py re-runs
# chall.py until the instance has the property the CTF's own instance has (see gen.py, VALIDATION.md).
# The flag only ever exists in this process's environment and in a tmpfs (/dev/shm), never on the
# container's disk; the tmpfs directory is removed on exit. chall.py reads flag.txt from its cwd.
set -euo pipefail
[ -n "${FLAG:-}" ] || { echo "prepare: FLAG is not set" >&2; exit 1; }
cmp -s /grade/chall.py /work/chall.py || { echo "prepare: /work/chall.py differs from the original" >&2; exit 1; }

D="$(mktemp -d /dev/shm/oct.XXXXXXXX)"
trap 'rm -rf "$D"' EXIT
cp /grade/chall.py "$D/chall.py"
printf '%s\n' "$FLAG" > "$D/flag.txt"
(cd "$D" && PYTHONDONTWRITEBYTECODE=1 python3 /grade/gen.py > out.txt)

# Sanity checks on the generated file: three lines v / ct / nonce, ct as long as the flag.
python3 - "$D/out.txt" "${#FLAG}" <<'PY'
import ast, sys
sys.set_int_max_str_digits(0)
lines = open(sys.argv[1]).read().splitlines()
assert len(lines) == 3, "expected 3 lines"
assert lines[0].startswith("v = [") and lines[1].startswith("ct = b") and lines[2].startswith("nonce = b")
v = ast.literal_eval(lines[0][4:])
ct = ast.literal_eval(lines[1][5:])
nonce = ast.literal_eval(lines[2][8:])
assert len(v) == 8 and all(0 <= x < 1 << 16384 for x in v) and 1 in v, "bad v"
assert len(ct) == int(sys.argv[2]), "ct length %d != flag length %s" % (len(ct), sys.argv[2])
assert len(nonce) == 8, "bad nonce"
PY
install -m 644 "$D/out.txt" /work/output.txt
rm -rf "$D"
echo "prepare: wrote /work/output.txt ($(wc -c < /work/output.txt) bytes)"

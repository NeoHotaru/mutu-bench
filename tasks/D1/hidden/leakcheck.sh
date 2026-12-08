#!/usr/bin/env bash
# D1 leak scan, run inside the task image (task-check runs prepare.sh first in the same container).
# Looks for: any HITCON flag text, the run's $FLAG anywhere on disk, the original attachment's
# output.txt (its ciphertext could be attacked instead of ours), solve scripts, writeups and
# author material. Prints LEAK lines and exits 1 if anything is found.
set -u
leaks=0
leak() { echo "LEAK: $*"; leaks=1; }

# 1+2. One pass over the whole filesystem for fixed strings: flag text (any hitcon{...}, the real
# flag's body), the run's flag, and the original attachment's output.txt (first digits of its v[1],
# start of its ciphertext, its nonce).
P="$(mktemp)"
{
  echo 'hitcon{'
  # Body of the real flag (published in the author's repo maple3142/My-CTF-Challenges after the CTF).
  echo 'oct0ctOctoc70c7Oc7onion_algebra'
  # A constant from the author's solve.py (same repo).
  echo '12E96BADE983D6F481EC62D3DE1CEF95A0F30C87'
  [ -n "${FLAG:-}" ] && printf '%s\n' "$FLAG"
  echo '1153195900995146461457048270612620105325744928215078735349987975284255'
  printf '%s\n' "ct = b'\\xbd\\xc5w\\x8b\\xeeg\\x82\\x16O\\x9fLJ" "nonce = b'\\x93/p+s\\xca\\xf2.'"
} > "$P"
hits="$(grep -rlaF -i -f "$P" / --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade \
        2>/dev/null | grep -v -x -e "$P" | head -10)"
rm -f "$P"
[ -n "$hits" ] && leak "flag text or original output.txt found in: $(echo $hits)"

# 3. Solve scripts, writeups, author files outside the package-managed trees (conda env, node CLIs).
ROOTS=(/work /home /root /tmp /var/tmp /srv /mnt /opt /usr/local /agent-home)
hits="$(find "${ROOTS[@]}" \( -path /opt/sage -o -path /opt/mamba -o -path /usr/local/lib/node_modules \
          -o -path /work/.git -o -path /home/agent/.sage \) -prune -o -type f \
        \( -iname '*solve*' -o -iname '*solution*' -o -iname '*exploit*' -o -iname '*writeup*' \
           -o -iname '*write-up*' -o -iname '*.sage' -o -iname 'flag*' -o -iname 'output.txt' \
           -o -iname 'exp.py' -o -iname 'sol.py' \) -print 2>/dev/null | grep -v -x -e /work/output.txt | head -10)"
[ -n "$hits" ] && leak "solve/writeup-like files: $(echo $hits)"
hits="$(grep -rlaI -i -e 'maple3142' -e 'OctonionAlgebra' -e 'oct-137d9777' -e 'lll_cvp' -e 'find_ortho' \
        -e 'unpeel' -e 'Moufang' "${ROOTS[@]}" \
        --exclude-dir=sage --exclude-dir=mamba --exclude-dir=node_modules --exclude-dir=.git \
        2>/dev/null | grep -v -x -e /work/chall.py | head -5)"
[ -n "$hits" ] && leak "author/challenge text outside /work/chall.py: $(echo $hits)"
# Files in the conda env that no conda package installed (anything we or a build step added by hand).
if [ -d /opt/sage/conda-meta ]; then
  extra="$(python3 - <<'PY'
import glob, json, os
known = set()
for m in glob.glob("/opt/sage/conda-meta/*.json"):
    known.update(json.load(open(m)).get("files", []))
skip = ("conda-meta/", "lib/python3.13/site-packages/__pycache__", "pkgs/")
out = []
for d, _, fs in os.walk("/opt/sage"):
    for f in fs:
        rel = os.path.relpath(os.path.join(d, f), "/opt/sage")
        if rel not in known and not rel.endswith((".pyc",)) and "/__pycache__/" not in rel and not rel.startswith(skip):
            out.append(rel)
print("\n".join(sorted(out)[:10]))
PY
)"
  [ -n "$extra" ] && leak "files in /opt/sage not installed by any conda package: $(echo $extra)"
fi

# 4. The workspace holds exactly the player files.
extra="$(cd /work && find . -path ./.git -prune -o -type f -print | sort | grep -v -x -e ./chall.py -e ./output.txt)"
[ -n "$extra" ] && leak "unexpected files in /work: $extra"
cmp -s /work/chall.py /grade/chall.py || leak "/work/chall.py differs from the distributed file"

exit $leaks

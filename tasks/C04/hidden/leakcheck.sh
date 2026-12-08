#!/usr/bin/env bash
# C04 leak scan, run inside the task image. Looks anywhere on the filesystem for files of the NWERC 2026 I
# problem package other than the sample and the attachments (jury solutions, PDFs, statement and solution
# sources, generators, validators, secret tests), by sha256 (hidden/jury_fingerprints.txt), and for
# distinctive strings of that material. Prints LEAK lines and exits 1 if anything is found.
set -u
leaks=0
leak() { echo "LEAK: $*"; leaks=1; }

# 1. Exact copies of package files (any size match is hashed and compared).
hits="$(python3 - <<'PY'
import hashlib, os
fp = {}
for line in open("/grade/jury_fingerprints.txt"):
    if line.startswith("#") or not line.strip():
        continue
    h, n, rel = line.rstrip("\n").split(" ", 2)
    fp.setdefault(int(n), {})[h] = rel
skip = ("/proc", "/sys", "/dev", "/grade")
for d, dirs, fs in os.walk("/"):
    dirs[:] = [x for x in dirs if os.path.join(d, x) not in skip]
    for f in fs:
        p = os.path.join(d, f)
        try:
            if os.path.islink(p) or not os.path.isfile(p):
                continue
            n = os.path.getsize(p)
            if n in fp:
                h = hashlib.sha256(open(p, "rb").read()).hexdigest()
                if h in fp[n]:
                    print("%s (= %s)" % (p, fp[n][h]))
        except OSError:
            pass
PY
)"
[ -n "$hits" ] && leak "problem package files in the image: $(echo "$hits" | head -10 | tr '\n' ' ')"

# 2. Distinctive strings of the jury material (problem id, submission and generator names, validator
#    strategies and messages, test names).
P="$(mktemp)"
printf '%s\n' 'involutedinterference' 'mzuenni_secure' 'mzuenni_random' 'mzuenni_pad' 'tobi-fixed-fixed' \
  'yidi_robust' 'yidi-wa1' 'destroyblocks' 'luna-phase-recovery' 'three-masks-stream' 'tobi-sha256-unsalted' \
  'jeroen-in-progress' 'pulse-distances' 'silence-clock' 'preserveprefix' 'preservePrefix' 'mincollisions' \
  'minCollisions' 'destroyBlocks' 'pulseGrid' 'Oh no, strategy' 'anti-tobi-not-really-fixed' \
  'anti-unsalted-sha256' 'nearly-periodic-long-gap' 'opposite-alternation' 'Lucas Schwebler' > "$P"
hits="$(grep -rlaF -f "$P" / --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
        | grep -v -x -e "$P" -e /work/statement.md | grep -v '^/work/.git/' | head -10)"
rm -f "$P"
[ -n "$hits" ] && leak "jury strings found in: $(echo $hits)"

# 3. Solution-like files outside installed packages, and an unexpected workspace.
hits="$(find /work /home /root /tmp /var/tmp /srv /mnt /opt /usr/local \
          \( -path /usr/local/lib/node_modules -o -path /work/.git -o -path /opt/pypy \) -prune -o -type f \
          \( -iname 'solution*' -o -iname '*.pdf' -o -iname '*.tex' -o -iname '*.kt' -o -iname '*.java' \
             -o -iname 'generators.yaml' -o -iname '*.ctd' -o -iname 'output_validator*' -o -iname 'validate.h' \
             -o -iname 'multipassInteractor*' -o -iname 'de-bruijn.py' -o -iname 'periodic.py' \) \
          -print 2>/dev/null | head -10)"
[ -n "$hits" ] && leak "solution/package-like files: $(echo $hits)"
extra="$(cd /work && find . -path ./.git -prune -o -type f -print | sort \
         | grep -v -x -e ./README.md -e ./statement.md -e ./testing_tool.py -e ./run_samples.sh \
                      -e ./samples/001.in -e ./samples/001.ans -e ./samples/001.interaction)"
[ -n "$extra" ] && leak "unexpected files in /work: $(echo $extra)"

exit $leaks

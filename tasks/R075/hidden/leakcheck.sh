#!/usr/bin/env bash
# R075 leak scan, run inside the task image with hidden/ at /grade. The image must not contain our hidden seeds or
# inputs, the contestants' standings or results, the validation solutions, or any editorial / write-up text.
# Prints LEAK lines and exits 1 if anything is found.
set -u
leaks=0
leak() { echo "LEAK: $*"; leaks=1; }
P=/grade/private
[ -d "$P" ] || { echo "LEAK-CHECK-ERROR: no /grade/private (run tasks/R075/fetch_private.sh)"; exit 1; }
SKIP='--exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade'

# 1. Exact copies (size + sha256) of the private files and of the first 50 hidden inputs.
T="$(mktemp -d)"
head -n 50 "$P/seeds.txt" > "$T/seeds.txt"
/opt/tools/bin/gen "$T/seeds.txt" -d "$T/in" > /dev/null 2>&1 || echo "LEAK-CHECK-ERROR: gen failed"
hits="$(python3 - "$T" "$P" <<'PY'
import hashlib, os, sys
t, p = sys.argv[1], sys.argv[2]
fp = {}
files = [os.path.join(p, f) for f in os.listdir(p)] + [os.path.join(t, "in", f) for f in os.listdir(os.path.join(t, "in"))]
for f in files:
    if os.path.isfile(f):
        b = open(f, "rb").read()
        for v in {b, b.replace(b"\r\n", b"\n"), b.replace(b"\n", b"\r\n")}:
            fp.setdefault(len(v), {})[hashlib.sha256(v).hexdigest()] = f
skip = ("/proc", "/sys", "/dev", "/grade", t)
for d, dirs, fs in os.walk("/"):
    dirs[:] = [x for x in dirs if os.path.join(d, x) not in skip]
    for f in fs:
        q = os.path.join(d, f)
        try:
            if os.path.islink(q) or not os.path.isfile(q):
                continue
            n = os.path.getsize(q)
            if n in fp:
                h = hashlib.sha256(open(q, "rb").read()).hexdigest()
                if h in fp[n]:
                    print("%s (= %s)" % (q, fp[n][h]))
        except OSError:
            pass
PY
)"
rm -rf "$T"
[ -n "$hits" ] && leak "private or hidden-test files in the image: $(echo "$hits" | head -10 | tr '\n' ' ')"

# 2. Distinctive strings: hidden seeds and the S of hidden inputs (sampled, 15+ digits so they cannot match by
#    chance), the humans.csv header, standings / results JSON fields, the validation solutions' comments,
#    editorial URLs.
S="$(mktemp)"
awk 'NR % 40 == 1 && length($1) >= 15 {print $1}' "$P/seeds.txt" > "$S"
tr -d '\r' < "$P/input.csv" | awk -F, 'NR > 1 && NR % 40 == 2 && length($3) >= 15 {print $3}' >> "$S"
head -1 "$P/humans.csv" | tr -d '\r' >> "$S"
printf '%s\n' '"UserScreenName"' '"TotalResult"' '"ContestScreenName":"ahc075' 'R075 validation baseline' \
  'R075 validation reference' 'contests/ahc075/editorial' 'ahc075/editorial' >> "$S"
hits="$(grep -rlaF -f "$S" / $SKIP 2>/dev/null | grep -v -x "$S" | head -10)"
rm -f "$S"
[ -n "$hits" ] && leak "private strings found in: $(echo $hits)"

# 3. Editorial / write-up / solution-like files outside installed packages, and an unexpected workspace.
hits="$(find /work /home /root /tmp /var/tmp /srv /mnt /opt /usr/local \
          \( -path /usr/local/lib/node_modules -o -path /work/.git -o -path /opt/venv \) -prune -o -type f \
          \( -iname '*editorial*' -o -iname '*writeup*' -o -iname 'solution*' -o -iname 'baseline*' \
             -o -iname 'reference*' -o -iname '*.pdf' -o -iname 'result*.csv' -o -iname 'seeds*.txt' \
             -o -iname 'standings*' -o -iname 'humans*' \) -print 2>/dev/null \
        | grep -v -x /opt/tools/seeds.txt | head -10)"
[ -n "$hits" ] && leak "editorial/solution/result-like files: $(echo $hits)"
# /opt/tools/seeds.txt is the tools' own list 0..99 (seeds of the example inputs).
[ "$(tr -d '\r' < /opt/tools/seeds.txt | tr '\n' ' ' | sed 's/ *$//')" = "$(seq -s ' ' 0 99)" ] \
  || leak "/opt/tools/seeds.txt is not the example seed list 0..99"
extra="$(cd /work && find . -path ./.git -prune -o -type f -print | sort \
         | grep -v -x -e ./score.sh -e ./.gitignore -e './in/00[0-9][0-9].txt')"
[ -n "$extra" ] && leak "unexpected files in /work: $(echo $extra)"
[ "$(ls /work/in | wc -l)" = 100 ] || leak "/work/in does not hold exactly the 100 example inputs"

exit $leaks

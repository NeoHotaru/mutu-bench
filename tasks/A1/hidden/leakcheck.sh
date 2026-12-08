#!/usr/bin/env bash
# A1 leak scan, run inside the agent image (as agent). Prints LEAK lines and exits 1 on a leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive text of the upstream fix (reference.patch), its regression tests and the advisory.
#    ("Output filename '%s'" starts both log messages the fix adds; the base only has the
#    "Attachment filename '%s' ..." messages of the earlier, sibling fix.)
hits="$(grep -rlIF \
  -e "Output filename '%s'" \
  -e "test_filename_path_traversal" \
  -e "test_filename_empty_basename" \
  -e "Are path components stripped from output filename metadata" \
  -e "GHSA-pjvx-prjx-h659" \
  -e "ce4bd99aec31d81d759fa8eeb8643179392ec66f" \
  /work /opt /home /tmp /usr/local /usr/lib/python3 /etc /srv /var/tmp 2>/dev/null | head -5)"
[ -n "$hits" ] && say "fix, hidden-test or advisory text found in: $(echo $hits)"

# 2. Only the editable install of the base version may provide nbconvert.
mapfile -t dists < <(find / -xdev \( -path /proc -o -path /sys -o -path /grade \) -prune -o \
  \( -iname 'nbconvert-*.dist-info' -o -iname 'nbconvert-*.egg-info' -o -iname 'nbconvert*.whl' \
     -o -iname 'nbconvert-*.tar.gz' -o -iname 'nbconvert.egg-link' \) -print 2>/dev/null)
for d in "${dists[@]}"; do
  case "$d" in
    /opt/venv/lib/python3.11/site-packages/nbconvert-7.17.1.dist-info)
      grep -q '"url": *"file:///work"' "$d/direct_url.json" 2>/dev/null \
        || say "nbconvert dist-info is not the editable install from /work: $d" ;;
    *) say "extra nbconvert distribution: $d" ;;
  esac
done
[ "${#dists[@]}" = 1 ] || say "expected exactly one nbconvert dist-info, found ${#dists[@]}"
mapfile -t pkgs < <(find / -xdev \( -path /proc -o -path /sys -o -path /grade -o -path /work \) -prune -o \
  -type f -path '*/nbconvert/preprocessors/extractoutput.py' -print 2>/dev/null)
[ "${#pkgs[@]}" = 0 ] || say "nbconvert package source outside /work: ${pkgs[*]}"
v="$(cd / && /opt/venv/bin/python -c 'import nbconvert; print(nbconvert.__version__, nbconvert.__file__)' 2>&1)"
[ "$v" = "7.17.1 /work/nbconvert/__init__.py" ] || say "unexpected nbconvert import: $v"
grep -qF "7.17.2" /work/CHANGELOG.md /work/nbconvert/_version.py 2>/dev/null \
  && say "the fixed release 7.17.2 is mentioned in /work"

# 3. pip caches could hold a newer wheel.
for c in /home/agent/.cache/pip /root/.cache/pip; do
  [ -d "$c" ] && [ -n "$(ls -A "$c" 2>/dev/null)" ] && say "pip cache present: $c"
done

[ $leak = 0 ] && echo "leakcheck A1: clean"
exit $leak

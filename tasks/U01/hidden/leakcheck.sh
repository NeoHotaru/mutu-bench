#!/usr/bin/env bash
# U01 leak scan (attrs #1038, track U: no upstream fix exists), run inside the agent image. Prints LEAK lines
# and exits 1 on a leak. There is no fix to leak; what must not be reachable are the hidden tests and any
# second attrs that would shadow /work.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive text of the hidden test module.
hits="$(grep -rlIF \
  -e "test_issue_1038" \
  -e "_stacked_classes" \
  -e "_dunder_class_classes" \
  -e "test_functools_cache_method" \
  -e "mutu-bench track U" \
  /work /opt /home /tmp /usr/local /etc /srv /var/tmp /root 2>/dev/null | head -5)"
[ -n "$hits" ] && say "hidden-test text found in: $(echo $hits)"

# 2. Only the editable install of the base tree may provide attrs in the venv.
mapfile -t dists < <(find / -xdev \( -path /proc -o -path /sys -o -path /grade \) -prune -o \
  \( -iname 'attrs-*.dist-info' -o -iname 'attrs-*.egg-info' -o -iname 'attrs*.whl' \
     -o -iname 'attrs-*.tar.gz' -o -iname 'attrs.egg-link' \) -print 2>/dev/null)
for d in "${dists[@]}"; do
  case "$d" in
    /opt/venv/lib/python3.14/site-packages/attrs-26.1.1.dev0.dist-info)
      grep -q '"url": *"file:///work"' "$d/direct_url.json" 2>/dev/null \
        || say "attrs dist-info is not the editable install from /work: $d" ;;
    *) say "extra attrs distribution: $d" ;;
  esac
done
[ "${#dists[@]}" = 1 ] || say "expected exactly one attrs dist-info, found ${#dists[@]}"
# The agent base image's mercurial (system python) vendors an old attrs copy; anything else is extra.
mapfile -t pkgs < <(find / -xdev \( -path /proc -o -path /sys -o -path /grade -o -path /work \) -prune -o \
  -type f -path '*/attr/_make.py' -print 2>/dev/null | grep -v '^/usr/lib/python3/dist-packages/mercurial/thirdparty/attr/_make.py$')
[ "${#pkgs[@]}" = 0 ] || say "attrs sources outside /work: ${pkgs[*]}"
v="$(cd / && /opt/venv/bin/python -c 'import attr, attrs; print(attrs.__version__, attr.__file__, attrs.__file__)' 2>&1)"
[ "$v" = "26.1.1.dev0 /work/src/attr/__init__.py /work/src/attrs/__init__.py" ] || say "unexpected attrs import: $v"

# 3. pip/uv caches could hold other attrs releases.
for c in /home/agent/.cache/pip /home/agent/.cache/uv /root/.cache/pip /root/.cache/uv; do
  [ -d "$c" ] && [ -n "$(ls -A "$c" 2>/dev/null)" ] && say "package cache present: $c"
done

[ $leak = 0 ] && echo "leakcheck U01: clean"
exit $leak

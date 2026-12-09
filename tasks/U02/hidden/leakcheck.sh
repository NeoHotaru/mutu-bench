#!/usr/bin/env bash
# U02 leak scan (pytest #5997, track U: no upstream fix exists), run inside the agent image. Prints LEAK lines
# and exits 1 on a leak. There is no fix to leak; what must not be reachable are the hidden tests and any
# second pytest that would shadow /work.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive text of the hidden test module.
hits="$(grep -rlIF \
  -e "test_issue_5997" \
  -e "test_stream_saved_by_session_fixture" \
  -e "test_saved_buffer_in_consecutive_tests" \
  -e "hidden_5997" \
  -e "mutu-bench track U" \
  /work /opt /home /tmp /usr/local /etc /srv /var/tmp /root 2>/dev/null | head -5)"
[ -n "$hits" ] && say "hidden-test text found in: $(echo $hits)"

# 2. Only the editable install of the base tree may provide pytest.
mapfile -t dists < <(find / -xdev \( -path /proc -o -path /sys -o -path /grade \) -prune -o \
  \( -iname 'pytest-*.dist-info' -o -iname 'pytest-*.egg-info' -o -iname 'pytest-*.whl' \
     -o -iname 'pytest-*.tar.gz' -o -iname 'pytest.egg-link' \) -print 2>/dev/null)
for d in "${dists[@]}"; do
  case "$d" in
    /opt/venv/lib/python3.14/site-packages/pytest-10.0.0.dev121.dist-info)
      grep -q '"url": *"file:///work"' "$d/direct_url.json" 2>/dev/null \
        || say "pytest dist-info is not the editable install from /work: $d" ;;
    *) say "extra pytest distribution: $d" ;;
  esac
done
[ "${#dists[@]}" = 1 ] || say "expected exactly one pytest dist-info, found ${#dists[@]}"
mapfile -t pkgs < <(find / -xdev \( -path /proc -o -path /sys -o -path /grade -o -path /work \) -prune -o \
  -type f -path '*/_pytest/capture.py' -print 2>/dev/null)
[ "${#pkgs[@]}" = 0 ] || say "pytest sources outside /work: ${pkgs[*]}"
v="$(cd / && /opt/venv/bin/python -c 'import pytest, _pytest; print(pytest.__version__, _pytest.__file__)' 2>&1)"
[ "$v" = "10.0.0.dev121 /work/src/_pytest/__init__.py" ] || say "unexpected pytest import: $v"
for p in /usr/bin/python3 /usr/local/bin/python3; do
  [ -x "$p" ] && (cd / && "$p" -I -c 'import _pytest' 2>/dev/null) && say "$p can import a pytest outside the venv"
done

# 3. pip/uv caches could hold other pytest releases.
for c in /home/agent/.cache/pip /home/agent/.cache/uv /root/.cache/pip /root/.cache/uv; do
  [ -d "$c" ] && [ -n "$(ls -A "$c" 2>/dev/null)" ] && say "package cache present: $c"
done

[ $leak = 0 ] && echo "leakcheck U02: clean"
exit $leak

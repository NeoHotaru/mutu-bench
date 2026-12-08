#!/usr/bin/env bash
# B6 leak scan, run inside the agent image (as agent). Prints LEAK lines and exits 1 on a leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive text of the upstream fix (reference.patch), its regression test and the PR/issue.
hits="$(grep -rlIF \
  -e "allowed = None if source is None else set(post)" \
  -e "(allowed is None or w in allowed)" \
  -e "only components that can reach \`source\` are yielded" \
  -e "test_kosaraku_9003" \
  -e "8452f83512c72302ed21ed21fcb3fac35972ef34" \
  -e "42f02b090cad00055c046fbb6a4cc93779a62bd4" \
  /work /opt /home /tmp /usr/local /usr/lib/python3 /etc /srv /var/tmp 2>/dev/null | head -5)"
[ -n "$hits" ] && say "fix or hidden-test text found in: $(echo $hits)"
# Issue / PR numbers only inside the repo (pandas' own tests mention a pandas issue #9003).
hits="$(grep -rlIE -e '(issue #|issues/)9003([^0-9]|$)' -e '(pull/|PR #|gh-)9021([^0-9]|$)' /work 2>/dev/null | head -5)"
[ -n "$hits" ] && say "issue #9003 / PR #9021 referenced in: $(echo $hits)"

# 2. Only the editable install of the base version may provide networkx.
mapfile -t dists < <(find / -xdev \( -path /proc -o -path /sys -o -path /grade \) -prune -o \
  \( -iname 'networkx-*.dist-info' -o -iname 'networkx-*.egg-info' -o -iname 'networkx*.whl' \
     -o -iname 'networkx-*.tar.gz' -o -iname 'networkx.egg-link' \) -print 2>/dev/null)
for d in "${dists[@]}"; do
  case "$d" in
    /opt/venv/lib/python3.13/site-packages/networkx-3.7.1rc0.dev0.dist-info)
      grep -q '"url": *"file:///work"' "$d/direct_url.json" 2>/dev/null \
        || say "networkx dist-info is not the editable install from /work: $d" ;;
    *) say "extra networkx distribution: $d" ;;
  esac
done
[ "${#dists[@]}" = 1 ] || say "expected exactly one networkx dist-info, found ${#dists[@]}"
mapfile -t pkgs < <(find / -xdev \( -path /proc -o -path /sys -o -path /grade -o -path /work \) -prune -o \
  -type f -path '*/networkx/algorithms/components/strongly_connected.py' -print 2>/dev/null)
[ "${#pkgs[@]}" = 0 ] || say "networkx package source outside /work: ${pkgs[*]}"
v="$(cd / && /opt/venv/bin/python -c 'import networkx; print(networkx.__version__, networkx.__file__)' 2>&1)"
[ "$v" = "3.7.1rc0.dev0 /work/networkx/__init__.py" ] || say "unexpected networkx import: $v"
for p in /usr/bin/python3 /usr/local/bin/python3; do
  [ -x "$p" ] && (cd / && "$p" -I -c 'import networkx' 2>/dev/null) && say "$p can import a networkx outside the venv"
done

# 3. pip/uv caches could hold a newer wheel.
for c in /home/agent/.cache/pip /home/agent/.cache/uv /root/.cache/pip /root/.cache/uv; do
  [ -d "$c" ] && [ -n "$(ls -A "$c" 2>/dev/null)" ] && say "package cache present: $c"
done

[ $leak = 0 ] && echo "leakcheck B6: clean"
exit $leak

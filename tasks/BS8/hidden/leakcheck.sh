#!/usr/bin/env bash
# BS8 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive lines the fix (reference.patch) or its tests add; none of them exists in the base tree.
cat > /tmp/bs8-markers <<'EOF'
regression_3593
rgtest!(r3593
hidden_3593
let exhausted = self.has_exceeded_match_limit()
The match limit was already reached
`match_by_line_fast_invert` returns `false` only
printing the rest of the input as matches
fix runaway output with -v, -m, and -A combined
EOF
hits=$(grep -rIlF -f /tmp/bs8-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade \
  --exclude-dir=target --exclude-dir=rustup 2>/dev/null | grep -v '^/tmp/bs8-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"

# 2. Published releases of the workspace crates in the cargo registry or git cache (the workspace uses
#    path dependencies, so none is needed).
for d in /opt/cargo/registry/src/*/ /opt/cargo/registry/cache/*/; do
  [ -d "$d" ] || continue
  for c in $(ls "$d" | grep -E '^(ripgrep|grep|grep-(cli|matcher|pcre2|printer|regex|searcher)|globset|ignore)-[0-9]' | sed 's/\.crate$//'); do
    say "registry has $c ($d)"
  done
done
[ -d /opt/cargo/git ] && [ -n "$(ls -A /opt/cargo/git 2>/dev/null)" ] && say "cargo git cache is not empty"

# 3. Other copies of the upstream repository (a clone with history, a second checkout).
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/searcher/src/searcher/core.rs' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the ripgrep sources: $(echo $others)"

[ $leak = 0 ] && echo "leakcheck BS8: clean"
exit $leak

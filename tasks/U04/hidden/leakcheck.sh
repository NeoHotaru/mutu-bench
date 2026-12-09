#!/usr/bin/env bash
# U04 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
# Track U: no upstream fix exists, so the scan looks for the hidden tests and for other typst trees.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive strings of the hidden test documents and checker.
cat > /tmp/u04-markers <<'MARK'
u04-result
tbl-body
tall-body
wide-body
small-body
body-page-counter
MARK
hits=$(grep -rIlF -f /tmp/u04-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade \
  --exclude-dir=target --exclude-dir=rustup 2>/dev/null | grep -v '^/tmp/u04-markers$' | head -5)
[ -n "$hits" ] && say "hidden-test strings found in: $(echo $hits)"

# 2. Other copies of the typst sources (a clone with history, a second checkout) and extra history.
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/typst-layout/src/flow/compose.rs' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the typst sources: $(echo $others)"
[ -d /work/.git ] && [ "$(git -C /work rev-list --count --all)" != 1 ] && say "extra git history in /work"

[ $leak = 0 ] && echo "leakcheck U04: clean"
exit $leak

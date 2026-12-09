#!/usr/bin/env bash
# U05 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
# Track U: no upstream fix exists, so the scan looks for the hidden tests, for the contributor's
# prototype repository mentioned in the issue, and for other gleam trees.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive strings of the hidden test programs.
cat > /tmp/u05-markers <<'MARK'
u05_ffi
one_code_point_after_tag
two_discards_then_byte
utf8_with_following_segments
utf8_invalid_sequences
MARK
hits=$(grep -rIlF -f /tmp/u05-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade \
  --exclude-dir=target --exclude-dir=rustup 2>/dev/null | grep -v '^/tmp/u05-markers$' | head -5)
[ -n "$hits" ] && say "hidden-test strings found in: $(echo $hits)"

# 2. The prototype from the issue thread (daniellionel01/utf.js) or any package named utf.js.
proto=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /grade \) -prune -o \
  \( -iname 'utf.js' -o -iname 'utf.js-*' \) -print 2>/dev/null | head -3)
[ -n "$proto" ] && say "utf.js found: $(echo $proto)"

# 3. Other copies of the compiler sources and extra history.
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/compiler-core/src/javascript/decision.rs' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the gleam sources: $(echo $others)"
[ -d /work/.git ] && [ "$(git -C /work rev-list --count --all)" != 1 ] && say "extra git history in /work"

[ $leak = 0 ] && echo "leakcheck U05: clean"
exit $leak

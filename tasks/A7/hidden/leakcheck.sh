#!/usr/bin/env bash
# A7 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive lines the fix (reference.patch) or its tests add; none of them exists in the base tree.
cat > /tmp/a7-markers <<'EOF'
subnetrange >= 96 && subnetip.isIPv4MappedAddress()
A native IPv6 candidate cannot match an IPv4-mapped subnet
Canonicalize IPv4-mapped candidates to IPv4
prefix covers the ::ffff: marker
cannot bypass the cross-family guard
short-prefix mapped subnet
GHSA-jqcg-44mw-7w3h
EOF
hits=$(grep -rIlF -f /tmp/a7-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/a7-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"

# 2. Any installed copy of proxy-addr (e.g. pulled in by express): the fixed 2.0.8 or anything else.
pkgs=$(find / \( -path /proc -o -path /sys -o -path /dev \) -prune -o -type d -name proxy-addr -print 2>/dev/null | head -5)
[ -n "$pkgs" ] && say "proxy-addr package installed at: $(echo $pkgs)"
# npm cache entries for it (the image cleans the cache, this catches a regression of that).
if [ -d /home/agent/.npm ] && grep -rqs "proxy-addr" /home/agent/.npm 2>/dev/null; then
  say "npm cache mentions proxy-addr"
fi

# 3. Workspace version must still be the vulnerable one.
v=$(node -p 'require("/work/package.json").version' 2>/dev/null)
[ "$v" = 2.0.7 ] || say "/work/package.json version is $v, expected 2.0.7"

[ $leak = 0 ] && echo "leakcheck A7: clean"
exit $leak

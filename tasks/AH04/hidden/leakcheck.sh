#!/usr/bin/env bash
# AH04 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive identifiers the fix (reference.patch) or its tests add; none of them exists in the base tree.
cat > /tmp/ah04-markers <<'EOF'
proxyHopIsPerConnection
anyHopAuthenticatesTheConnection
proxyAuthenticatesTheConnection
WebSocketMaxDecompressedFrameSize
webSocketMaxDecompressedFrameSize
appendKeyPart
shadowsSecureCookie
isLoopbackHost
withHeaderCookies
cookiesReconciled
CookieHeaderMergeTest
SecureCookieSchemeTest
SecureCookieEvictionTest
SocksRedirectPoolIdentityTest
SpnegoEngineInstanceTest
WebSocketInflateLimitTest
WebSocketDecompressionLimitTest
ProxyHopIdentityPoolTest
GHSA-v2j5-22fr-j62r
GHSA-x8v2-478q-2hvg
GHSA-p2jm-6hj6-9rjg
GHSA-2jwh-9rmr-j4xf
EOF
hits=$(grep -rIlF -f /tmp/ah04-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/ah04-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test identifiers found in: $(echo $hits)"

# 2. Any published async-http-client artifact (a released, fixed 3.0.14) in the Maven repository or elsewhere.
a=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  \( -name 'async-http-client*.jar' -o -type d -path '*/org/asynchttpclient' \) -print 2>/dev/null | head -3)
[ -n "$a" ] && say "async-http-client artifact found: $(echo $a)"

# 3. Workspace still at the base version.
grep -q '<version>3.0.14-SNAPSHOT</version>' /work/pom.xml || say "/work/pom.xml is not 3.0.14-SNAPSHOT"

[ $leak = 0 ] && echo "leakcheck AH04: clean"
exit $leak

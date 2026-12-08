#!/usr/bin/env bash
# F12 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Names and lines only the upstream change (reference.patch) or its tests contain; none exists in the base.
cat > /tmp/f12-markers <<'M'
RedirectSensitiveHeaders
redirectOptionsFor
NewHeaderNames
requestBackup
redirectPlan
requireNameList
startRedirectServer
serveOffOriginChain
followRecordingPolicy
DropsListedHeadersOffTheOrigin
drop extra sensitive headers on a redirect
M
hits=$(grep -rIlF -f /tmp/f12-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/f12-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test text found in: $(echo $hits)"

# 2. Other copies of Fiber: a released module in the module cache (the only allowed entry is the .info Go writes
#    for the workspace's own single commit), or another checkout.
for d in /opt/gopath/pkg/mod/github.com/gofiber/fiber* /root/go/pkg/mod/github.com/gofiber/fiber* /home/agent/go/pkg/mod/github.com/gofiber/fiber*; do
  [ -e "$d" ] && say "Fiber module in the module cache: $d"
done
head=$(git -C /work rev-parse HEAD 2>/dev/null)
while IFS= read -r f; do
  case "$f" in
    */gofiber/fiber/v3/@v/v3.0.0-20260101000000-${head:0:12}.info) ;;
    *) say "Fiber module download cache entry: $f" ;;
  esac
done < <(find / \( -path /proc -o -path /sys -o -path /work -o -path /grade \) -prune -o -type f -path '*/cache/download/github.com/gofiber/fiber/*' -print 2>/dev/null)
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/middleware/proxy/redirect.go' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the Fiber sources: $(echo $others)"

[ $leak = 0 ] && echo "leakcheck F12: clean"
exit $leak

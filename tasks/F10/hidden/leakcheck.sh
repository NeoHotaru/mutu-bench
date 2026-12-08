#!/usr/bin/env bash
# F10 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Names and lines only the upstream change (reference.patch) or its tests contain; none exists in the base.
cat > /tmp/f10-markers <<'M'
dropScenarioShortcuts
selectScenarios
dropScenarioThresholds
checkScenarioConflicts
readConfigLayers
--scenario overrode
--scenario skipped thresholds
requires at least one scenario name
--scenario cannot be combined
run scenarios by name
scenariosScript
TestRunScenariosOnce
TestScenariosFilterArchive
Add `--scenario` to select scenarios
M
hits=$(grep -rIlF -f /tmp/f10-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/f10-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test text found in: $(echo $hits)"

# 2. Other copies of k6: a k6 module in a module cache (the only allowed entry is the .info file Go writes for the
#    workspace's own single commit when k6 is installed from /work), or another checkout of internal/cmd.
head12=$(git -C /work rev-parse HEAD 2>/dev/null | cut -c1-12)
while IFS= read -r f; do
  case "$f" in
    */cache/download/go.k6.io/k6/v2/@v/v2.0.0-20260101000000-$head12.info) ;;
    *) say "k6 module in a module cache: $f" ;;
  esac
done < <(find / \( -path /proc -o -path /sys -o -path /work -o -path /grade \) -prune -o -type f   \( -path '*/pkg/mod/go.k6.io/k6*' -o -path '*/cache/download/go.k6.io/k6/*' \) -print 2>/dev/null)
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/internal/cmd/once.go' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the k6 sources: $(echo $others)"
# The installed k6 binary must be the base build (built from /work's single commit).
if [ -x /opt/gopath/bin/k6 ]; then
  head=$(git -C /work rev-parse --short=10 HEAD 2>/dev/null)
  /opt/gopath/bin/k6 version 2>/dev/null | grep -q "commit/$head" || say "/opt/gopath/bin/k6 is not the base build"
fi

[ $leak = 0 ] && echo "leakcheck F10: clean"
exit $leak

#!/usr/bin/env bash
# U03 leak scan (kustomize #4845, track U: no upstream fix exists), run inside the agent image. Prints LEAK lines
# and exits 1 on a leak. There is no fix to leak; what must not be reachable are the hidden tests, the throwaway
# special case used to check the grader, and any second copy of the kustomize modules that could shadow /work.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive text of the hidden test file and of the throwaway grader check.
hits="$(grep -rlIF \
  -e "TestIssue4845" \
  -e "check4845" \
  -e "build4845" \
  -e "substitute-then-build" \
  -e "BUILD_NUMBER_PLACEHOLDER" \
  -e "DB_PORT_PLACEHOLDER" \
  -e "mutu-bench track U" \
  -e "mutu-bench U03" \
  /work /home /tmp /opt /usr/local /root /etc /srv /var/tmp 2>/dev/null | head -5)"
[ -n "$hits" ] && say "hidden-test or grader-check text found in: $(echo $hits)"

# 2. No other copy of the kustomize sources (module cache, a second checkout) and no extra history.
others="$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  \( -path '*/sigs.k8s.io/kustomize/*' -o -path '*/sigs.k8s.io/kustomize' -o -name 'kustomize-*.zip' \) -print 2>/dev/null | head -3)"
[ -n "$others" ] && say "another copy of the kustomize sources: $(echo $others)"
[ -d /work/.git ] && [ "$(git -C /work rev-list --count --all)" != 1 ] && say "extra git history in /work"

# 3. The Go workspace must resolve the kustomize modules to /work.
mods="$(cd /work/api && GOFLAGS=-buildvcs=false GOPROXY=off go list -m -f '{{.Path}}={{.Dir}}' \
  sigs.k8s.io/kustomize/api sigs.k8s.io/kustomize/kyaml sigs.k8s.io/kustomize/kustomize/v5 2>&1 | tr '\n' ' ')"
[ "$mods" = "sigs.k8s.io/kustomize/api=/work/api sigs.k8s.io/kustomize/kyaml=/work/kyaml sigs.k8s.io/kustomize/kustomize/v5=/work/kustomize " ] \
  || say "unexpected module resolution: $mods"

[ $leak = 0 ] && echo "leakcheck U03: clean"
exit $leak

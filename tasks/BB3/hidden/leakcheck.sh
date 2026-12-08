#!/usr/bin/env bash
# BB3 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive names and lines the fixes (reference.patch) or their tests add; none of them exists in the base.
cat > /tmp/bb3-markers <<'EOF'
moveCapturingTestAndUpdateIntoBody
_callSpread
"callSpread"
helpers/callSpread
skipTransparentExprWrapperNodes(node.left)
nullish-callee-evaluation-order
call-spread-helper-context
for-test-closure
for-update-closure
for-test-update-closure
transparent-expr-wrappers
closures in for-loop test and update capture wrong binding
evaluate arguments before checking callee
memoise wrapped targets in logical assignment
EOF
hits=$(grep -rIlF -f /tmp/bb3-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/bb3-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"
# The two manifests of #18527 gain that workspace dependency; at the base neither declares it.
for p in exponentiation-operator logical-assignment-operators; do
  grep -q 'helper-skip-transparent-expression-wrappers' "/work/packages/babel-plugin-transform-$p/package.json" \
    && say "transform-$p already depends on helper-skip-transparent-expression-wrappers"
done

# 2. Published copies of the four plugins or @babel/helpers newer than the ones the base lockfile resolves
#    (a later release could carry the fixes): every copy in node_modules and every yarn cache archive must
#    be a version the base yarn.lock resolves.
PKGS='plugin-transform-block-scoping|plugin-transform-spread|plugin-transform-logical-assignment-operators|plugin-transform-exponentiation-operator|helpers'
while IFS= read -r pj; do
  nv=$(node -e 'const p=require(process.argv[1]);console.log(p.name+"@npm:"+p.version)' "$pj" 2>/dev/null)
  [ -z "$nv" ] && continue
  grep -qF "resolution: \"$nv\"" /work/yarn.lock || say "copy not resolved by the base lockfile: $nv ($pj)"
done < <(find / \( -path /proc -o -path /sys -o -path /dev -o -path /grade \) -prune -o -type f -path '*node_modules/@babel/*/package.json' -print 2>/dev/null \
  | grep -E "node_modules/@babel/($PKGS)/package\.json$")
for z in /home/agent/.yarn/berry/cache/@babel-*.zip; do
  [ -e "$z" ] || continue
  b=$(basename "$z")
  echo "$b" | grep -qE "^@babel-($PKGS)-npm-" || continue
  name=$(echo "$b" | sed -E 's/^@babel-(.*)-npm-([0-9][^-]*)-.*$/@babel\/\1@npm:\2/')
  grep -qF "resolution: \"$name\"" /work/yarn.lock || say "yarn cache holds $name, not resolved by the base lockfile"
done

# 3. Other copies of the upstream repository (a clone with history, a second checkout).
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/babel-plugin-transform-block-scoping/src/loop.ts' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the babel sources: $(echo $others)"
[ -d /work/.git ] && [ "$(git -C /work rev-list --count --all)" != 1 ] && say "extra git history in /work"

[ $leak = 0 ] && echo "leakcheck BB3: clean"
exit $leak

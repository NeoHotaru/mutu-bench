#!/usr/bin/env bash
# BB5 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive lines the fixes (reference.patch) or their tests add; none of them exists in the base.
cat > /tmp/bb5-markers <<'EOF'
systemExportIifeStartsStatement
renderSystemExportForLoop
cannotBeRenderedAsExportsMember
isDeclaredInMultiDeclaratorSingleStatement
scopeShadowsExportedBindings
isDeclaredWithoutBinding
isSimpleCatchParameter
const isDelete = this.isDeleteTarget();
getSystemExportRecorder
throws for deleting existing namespace members
parenthesizes system export updates for destructuring
updates system exports for bindings assigned in for-of and for-in heads
updates system exports for var bindings in for-of and for-in heads
Preserve namespace property references in delete expressions
Fix system format updates for destructuring and for-loop assignments
EOF
hits=$(grep -rIlF -f /tmp/bb5-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade \
  --exclude-dir=target --exclude-dir=rustup 2>/dev/null | grep -v '^/tmp/bb5-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"

# 2. Any rollup release that already contains the fixes (>= 4.68.1) anywhere in node_modules or the npm
#    cache. The repo's own devDependency is rollup 4.67.4 (older than the base, fine).
while IFS= read -r pj; do
  v=$(node -e 'const p=require(process.argv[1]);if(p.name==="rollup"||/^@rollup\/(rollup-|wasm-node|browser)/.test(p.name))console.log(p.name+"@"+p.version)' "$pj" 2>/dev/null)
  [ -z "$v" ] && continue
  ver=${v##*@}
  if node -e 'const [a,b,c]=process.argv[1].split(/[.-]/).map(Number);process.exit(a>4||(a===4&&(b>68||(b===68&&c>=1)))?0:1)' "$ver"; then
    say "fixed rollup release in node_modules: $v ($pj)"
  fi
done < <(find / \( -path /proc -o -path /sys -o -path /dev -o -path /grade \) -prune -o \
  -type f -path '*node_modules/*rollup*/package.json' -print 2>/dev/null | grep -E '/(rollup|@rollup/[^/]+)/package\.json$')
[ -d /home/agent/.npm/_cacache ] && grep -rlsE '"rollup".*"4\.(6[89]|[7-9][0-9])\.' /home/agent/.npm/_cacache/index-v5 2>/dev/null | head -1 | grep -q . \
  && say "npm cache holds a newer rollup"

# 3. Other copies of the upstream repository (a clone with history, a second checkout).
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/src/ast/nodes/VariableDeclaration.ts' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the rollup sources: $(echo $others)"
[ -d /work/.git ] && [ "$(git -C /work rev-list --count --all)" != 1 ] && say "extra git history in /work"

[ $leak = 0 ] && echo "leakcheck BB5: clean"
exit $leak

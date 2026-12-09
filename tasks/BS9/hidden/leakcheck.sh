#!/usr/bin/env bash
# BS9 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Names and lines only the fix (reference.patch) or its tests contain; none of them exists in the base tree.
cat > /tmp/bs9-markers <<'M'
_isKeywordTerminator
getUnsignedByteFromBuffer
core#1849
AsyncKeywordTerminator1849Test
keywordFollowedByStructureAtRoot
keywordFollowedByStructureInContainer
nonStdNumberFollowedByStructure
rejects keyword literal immediately followed
M
hits=$(grep -rIlF -f /tmp/bs9-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/bs9-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"
c=$(grep -rlaF -e '_isKeywordTerminator' -e 'getUnsignedByteFromBuffer' /work/target /home/agent/.m2 2>/dev/null | head -3)
[ -n "$c" ] && say "compiled fix in: $(echo $c)"

# 2. Any tools.jackson.core artifact (a published 3.x jackson-core could carry the fix). The build needs none:
#    jackson-core is the project itself.
j=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work \) -prune -o \
  \( -path '*/tools/jackson/core/jackson-core*' -o -name 'jackson-core-3*.jar' \) -print 2>/dev/null | head -3)
[ -n "$j" ] && say "published jackson-core 3.x found: $(echo $j)"

# 3. Workspace still at the base version.
grep -q '<version>3.4.0-SNAPSHOT</version>' /work/pom.xml || say "/work/pom.xml is not 3.4.0-SNAPSHOT"
grep -q '#1849' /work/release-notes/VERSION && say "release notes mention #1849"

[ $leak = 0 ] && echo "leakcheck BS9: clean"
exit $leak

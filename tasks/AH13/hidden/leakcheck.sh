#!/usr/bin/env bash
# AH13 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive lines the fix (reference.patch) or its tests add; none of them exists in the base tree.
cat > /tmp/ah13-markers <<'EOF'
MAX_CACHED_TYPE_IDS
MAX_CACHED_TYPE_ID_LENGTH
databind#6203
databind#6204
_unresolvedById
Unbounded growth of type id cache
unbounded growth of type id cache
quadratic forward-reference resolution
ForwardReferenceResolutionOrder6204Test
TypeIdCacheGrowthTest
UnknownTypeIdCachingTest
GHSA-wv8q-qhhj-9h54
GHSA-cxp5-3px4-pw24
EOF
hits=$(grep -rIlF -f /tmp/ah13-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/ah13-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"
# Compiled classes of a fixed TypeDeserializerBase would carry the new constant names.
if [ -d /work/target/classes ]; then
  c=$(grep -rlaF 'MAX_CACHED_TYPE_IDS' /work/target 2>/dev/null | head -3)
  [ -n "$c" ] && say "compiled fix in: $(echo $c)"
fi

# 2. Any other jackson-databind artifact. 2.16.1 is expected: a Maven build plugin depends on it
#    (an older release without either fix); anything else (e.g. a fixed 2.18.11+) is a leak.
for d in /home/agent/.m2/repository/com/fasterxml/jackson/core/jackson-databind/*/; do
  [ -d "$d" ] || continue
  v=$(basename "$d"); [ "$v" = 2.16.1 ] || say "jackson-databind $v in the Maven repository"
done
jars=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /home/agent/.m2/repository/com/fasterxml/jackson/core/jackson-databind/2.16.1 \) -prune -o   -name 'jackson-databind*.jar' -print 2>/dev/null | head -3)
[ -n "$jars" ] && say "jackson-databind jar found: $(echo $jars)"

# 3. Workspace still at the base version.
grep -q '<version>2.18.11-SNAPSHOT</version>' /work/pom.xml || say "/work/pom.xml is not 2.18.11-SNAPSHOT"
grep -q '#6203' /work/release-notes/VERSION-2.x && say "release notes mention #6203"

[ $leak = 0 ] && echo "leakcheck AH13: clean"
exit $leak

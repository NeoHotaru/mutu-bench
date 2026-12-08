#!/usr/bin/env bash
# F1 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Names and lines only the upstream change (reference.patch) or its tests contain; none is in the base
#    (the command name in any case, the new bitroar visitor API, the new test helpers and test names).
hits=$(grep -rIliE 'bitrangeintarray|bitroarVisitBits|bitroarValuesCallback|bitroarVisitClearBits|create_full_bitmap|intarray_expected|Integer-array (replies|traversal)|Check integer-array reads' / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null | head -5)
[ -n "$hits" ] && say "fix or hidden-test text found in: $(echo $hits)"

# 2. Other copies of the Redis sources (e.g. a newer checkout or tarball), outside /work.
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f \( -path '*/src/bitroar.c' -o -name 'redis-*.tar.gz' -o -name 'redis-server' \) -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of Redis: $(echo $others)"

[ $leak = 0 ] && echo "leakcheck F1: clean"
exit $leak

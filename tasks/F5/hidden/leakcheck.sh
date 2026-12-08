#!/usr/bin/env bash
# F5 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Names and lines only the upstream change (reference.patch) or its tests contain; none exists in the base.
#    Distinctive ones image-wide; short method names (glib and others have a get_uint16) only where simdjson
#    code could be: /work, /opt, /home, /tmp, /usr/local.
cat > /tmp/f5-markers <<'M'
SIMDJSON_SUPPORTS_FLOAT32_T
SIMDJSON_SUPPORTS_FLOAT64_T
float32_getters
float64_getters
get_uint16_values
check_narrow_integer
SIMDJSON_NARROW_GETTER
Add On-Demand getters for narrower integers
M
cat > /tmp/f5-markers-local <<'M'
get_uint16
get_int16
get_uint8
get_int8
get_float32
get_float64
narrow_integer
M
hits=$(grep -rIlF -f /tmp/f5-markers /   --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null   | grep -v '^/tmp/f5-markers' | head -5)
[ -n "$hits" ] && say "fix or hidden-test text found in: $(echo $hits)"
hits=$(grep -rIlF -f /tmp/f5-markers-local /work /opt /home /tmp /usr/local 2>/dev/null   | grep -v '^/tmp/f5-markers' | head -5)
[ -n "$hits" ] && say "new getter names found in: $(echo $hits)"

# 2. Other copies of simdjson (a newer release, a clone with history, a system package).
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  \( -name 'value-inl.h' -path '*ondemand*' -o -name 'simdjson.h' -o -iname 'libsimdjson*' \) -print 2>/dev/null | head -3)
[ -n "$others" ] && say "simdjson sources or library outside /work: $(echo $others)"
dpkg -l 2>/dev/null | grep -qi simdjson && say "a simdjson system package is installed"
[ -d /work/.git ] && [ "$(git -C /work rev-list --count --all 2>/dev/null)" != 1 ] && say "git history in /work"

# 3. The CPM cache holds only the three dependencies the developer build downloads.
for d in /opt/cpm-cache/*; do
  case "${d##*/}" in counters|cxxopts|simdjson-data|cpm) ;; *) say "unexpected CPM cache entry: $d" ;; esac
done

[ $leak = 0 ] && echo "leakcheck F5: clean"
exit $leak

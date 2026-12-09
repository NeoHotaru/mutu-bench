#!/usr/bin/env bash
# BS7 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Names and lines only the fix (reference.patch) or its tests contain; none of them exists in the base tree.
cat > /tmp/bs7-markers <<'M'
mediaTypeVariants
Issue #15590
issue #15590
A template file may be stored once per media type
which must be selected by output format, e.g. not by all.xml or all.txt
TestTemplatesBySuffixWithOutputFormatsSharingSuffix
TestTemplatesBySuffixDoesNotOverrideSpecialPurposeTemplates
TestTemplatesBySuffixUnusedTemplates
TestTemplatesBySuffixExistsWhenFirstCopyIsRejected
TestRebuildBaseofSharedSuffix
TestRebuildLayoutSharedSuffix
Store suffix-only templates once per media type
M
hits=$(grep -rIlF -f /tmp/bs7-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade --exclude-dir=gocache 2>/dev/null \
  | grep -v '^/tmp/bs7-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"
c=$(grep -rlaF 'mediaTypeVariants' /opt/gocache /opt/gopath/bin 2>/dev/null | head -3)
[ -n "$c" ] && say "compiled fix in: $(echo $c)"

# 2. Another copy of hugo's sources (a hugo module in the module cache, a second checkout).
m=$(find /opt/gopath/pkg/mod -maxdepth 3 -path '*gohugoio/hugo@*' 2>/dev/null | head -3)
[ -n "$m" ] && say "hugo module in the module cache: $(echo $m)"
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/tpl/tplimpl/templatestore.go' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the hugo sources: $(echo $others)"

[ $leak = 0 ] && echo "leakcheck BS7: clean"
exit $leak

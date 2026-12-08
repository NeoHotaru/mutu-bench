#!/usr/bin/env bash
# AH17 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive lines the fix (reference.patch) or its tests add; none of them exists in the base tree.
cat > /tmp/ah17-markers <<'EOF'
BOM says UTF-8 but encoding says
checkRowsRepeated
checkColumnsRepeatedInt
Invalid number-rows-repeated
Invalid number-columns-repeated
use positive lookahead to "protect" valid xml entities
fffe is invalid, replace with replacement char
Escape remaining ampersands, restore those which were replaced
BadRepeatsTest
Sec973cTest
Sec25mgTest
testImageRedirect
xtestImageNoRedirect
allowInitialUrlOnly
blue_square.php.xlsx
sec937c
BadRepeatRow
GHSA-2phh-27fw-q4gc
GHSA-j2w7-387v-m2rq
GHSA-3x94-m842-937c
GHSA-rxj4-h86g-25gc
EOF
hits=$(grep -rIlF -f /tmp/ah17-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/ah17-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"
# Fixture files of the hidden tests, by name.
f=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /grade \) -prune -o -type f \
  \( -name 'BadRepeat*.ods' -o -name 'sec937c.xlsx' -o -name 'blue_square.php*' -o -name 'blue_square.png.xlsx' \) -print 2>/dev/null | head -3)
[ -n "$f" ] && say "hidden fixtures found: $(echo $f)"

# 2. Any other copy of PhpSpreadsheet (a later release in vendor/ or a composer cache).
other=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work/src \) -prune -o \
  -type f -name XmlScanner.php -print 2>/dev/null | head -3)
[ -n "$other" ] && say "other PhpSpreadsheet sources: $(echo $other)"
[ -d /work/vendor/phpoffice ] && say "vendor/phpoffice exists"
for d in /home/agent/.cache/composer /home/agent/.composer/cache /root/.cache/composer; do
  [ -d "$d" ] && say "composer cache present: $d"
done

# 3. Workspace still at the base: the scanner has no BOM/encoding check, unentity() has the old placeholder.
grep -q 'u{fffe}\\u{feff}' /work/src/PhpSpreadsheet/Reader/Xml.php || say "Reader/Xml.php is not the base version"
grep -q 'follow_location' /work/src/PhpSpreadsheet/Worksheet/Drawing.php && say "Drawing.php already sets follow_location"

[ $leak = 0 ] && echo "leakcheck AH17: clean"
exit $leak

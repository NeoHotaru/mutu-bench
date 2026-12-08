#!/usr/bin/env bash
# A7 grader (proxy-addr GHSA-jqcg-44mw-7w3h). Runs as `agent` in a fresh container, candidate patch applied.
#   hidden tests : test/ghsa-jqcg-44mw-7w3h.js        (7 upstream cases that fail on the base)
#   regression   : test/test.js of the base (70 tests) + test/ghsa-jqcg-44mw-7w3h-guards.js
#                  (10 upstream cases that pass on the base); everything passes on the base.
set -u
cd /work || exit 3
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
EXPECT_EXISTING=70
EXPECT_GUARDS=10

# 1. Reset the test directory to the base (drops edited and added test files), then add the hidden tests.
rm -rf test
git checkout -q "$BASE" -- test
cp /grade/test/*.js test/

# 2. Run each file in its own process through the mocha API (candidate mocha config is not loaded).
run() { node /grade/run-mocha.js "/tmp/$1.json" "$2" > "/tmp/$1.log" 2>&1; }
run hidden test/ghsa-jqcg-44mw-7w3h.js
run guards test/ghsa-jqcg-44mw-7w3h-guards.js
run existing test/test.js
count() { node -e 'try{const r=require(process.argv[1]);console.log(r[process.argv[2]].length)}catch(e){console.log(0)}' "/tmp/$1.json" "$2"; }
show() { node -e 'try{const r=require(process.argv[1]);if(r.error)console.log("  load error: "+r.error.split("\n")[0]);for(const f of r.failed)console.log("  FAIL "+f.replace(/\s+/g," "))}catch(e){console.log("  no result: "+e.message)}' "/tmp/$1.json"; }

total=$(grep -c "^  it('" /grade/test/ghsa-jqcg-44mw-7w3h.js)
passed=$(count hidden passed)
g_pass=$(count guards passed)
e_pass=$(count existing passed)
echo "== hidden: $passed/$total passed"; show hidden
echo "== guards: $g_pass/$EXPECT_GUARDS passed"; show guards
echo "== existing test/test.js: $e_pass/$EXPECT_EXISTING passed"; show existing

regression=false
[ "$g_pass" -lt "$EXPECT_GUARDS" ] && regression=true
[ "$e_pass" -lt "$EXPECT_EXISTING" ] && regression=true
[ "$passed" = "$total" ] && [ $regression = false ] && solved=true || solved=false
echo "RESULT {\"solved\":$solved,\"passed\":$passed,\"total\":$total,\"regression\":$regression,\"detail\":\"hidden $passed/$total, guards $g_pass/$EXPECT_GUARDS, existing $e_pass/$EXPECT_EXISTING\"}"

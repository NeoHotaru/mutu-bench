#!/usr/bin/env bash
# AH17 grader (PhpSpreadsheet: 4 advisories). Runs as `agent` in a fresh container, candidate patch already
# applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden tests : 8 tests in hidden/tests (see hidden_tests.txt), all fail on the base
#   regression   : the whole existing PHPUnit suite + 4 upstream guard cases that pass on the base
#                  (base_pass.txt = tests that passed on the base in 3 runs, offline)
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":8,"regression":false,"detail":"no /work"}'; exit 0; }
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. Tests and PHPUnit configuration back to the base version; drop files the candidate added there.
git checkout -q "$BASE" -- tests phpunit.xml.dist
git clean -fdxq -- tests
rm -f phpunit.xml phpunit.xml.dist.bak .phpunit.result.cache

# 2. Hidden tests (upstream regression tests, partly rewritten, see VALIDATION.md) and their fixtures.
cp -r /grade/tests/. tests/

# 3. One run of the whole unit suite (includes the hidden files). Output to a file: ServerTest starts
#    `php -S`, which would keep a pipe open.
PHPUNIT=(php -d memory_limit=2048M vendor/bin/phpunit -c phpunit.xml.dist --no-progress --colors=never)
timeout 2100 "${PHPUNIT[@]}" --log-junit /tmp/grade.xml > /tmp/phpunit.log 2>&1
echo "phpunit exit $?"
grep -E '^(Tests:|OK )' /tmp/phpunit.log | tail -3
pkill -f 'php -S localhost:8080' 2>/dev/null

/usr/bin/python3 -I /grade/evaluate.py /tmp/grade.xml /grade/hidden_tests.txt /grade/base_pass.txt -- "${PHPUNIT[@]}"

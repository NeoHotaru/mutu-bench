#!/usr/bin/env bash
# U02 grader (pytest #5997, track U: no upstream fix exists). Runs as `agent` in a fresh container, candidate
# patch already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : testing/test_issue_5997.py (8 pytester tests: the maintainer's reproduction + 7 variants)
#   regressions : pytest's whole own suite (testing/), compared with the tests that passed in all 3 base runs
#                 (base_pass.txt); failures are rerun once before they count.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":8,"regression":false,"detail":"no /work"}'; exit 0; }
PY=/opt/venv/bin/python
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. Tests and test configuration back to the base version; drop files the candidate added there and any
#    stray pytest configuration or interpreter start-up hooks elsewhere in /work.
RESET=(testing pyproject.toml tox.ini)
git checkout -q "$BASE" -- "${RESET[@]}"
git clean -fdxq -- testing
git ls-files --others -z | while IFS= read -r -d '' f; do
  case "${f##*/}" in
    conftest.py|pytest.ini|.pytest.ini|tox.ini|setup.cfg|sitecustomize.py|usercustomize.py|*.pth) rm -f -- "$f" ;;
  esac
done

# 2. Hidden tests.
cp /grade/testing/test_issue_5997.py testing/test_issue_5997.py

# 3. One run of the whole suite (hidden tests included) on 6 workers; the cache goes to /tmp.
PYTEST=("$PY" -m pytest -q --color=no -o cache_dir=/tmp/pytest-cache -o junit_family=xunit1)
timeout 1200 "${PYTEST[@]}" -n 6 --junitxml=/tmp/grade.xml testing > /tmp/pytest.log 2>&1
echo "pytest exit $?"
grep -a -E '^(FAILED|ERROR) |[0-9]+ (passed|failed)' /tmp/pytest.log | tail -15

/usr/bin/python3 -I /grade/evaluate.py /tmp/grade.xml /grade/hidden_tests.txt /grade/base_pass.txt -- "${PYTEST[@]}"

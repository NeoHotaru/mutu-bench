#!/usr/bin/env bash
# B6 grader (networkx #9003). Runs as `agent` in a fresh container, candidate patch already applied
# to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":1,"regression":false,"detail":"no /work"}'; exit 0; }
PY=/opt/venv/bin/python
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. Every tests/ directory and the test configuration back to the base version; drop files the
#    candidate added there.
mapfile -t TESTDIRS < <(git ls-tree -r -d --name-only "$BASE" | grep -E '(^|/)tests$')
RESET=(pyproject.toml "${TESTDIRS[@]}")
while IFS= read -r f; do RESET+=("$f"); done \
  < <(git ls-tree -r --name-only "$BASE" | grep -E '(^|/)(conftest\.py|pytest\.ini|tox\.ini|setup\.cfg)$')
git checkout -q "$BASE" -- "${RESET[@]}"
git clean -fdxq -- "${TESTDIRS[@]}"
git ls-files --others -z | while IFS= read -r -d '' f; do
  case "${f##*/}" in
    conftest.py|pytest.ini|tox.ini|setup.cfg|sitecustomize.py|usercustomize.py|*.pth) rm -f -- "$f" ;;
  esac
done

# 2. Hidden test: the fix PR's version of the test module (adds test_kosaraku_9003, made
#    order-insensitive, see VALIDATION.md).
cp /grade/networkx/algorithms/components/tests/test_strongly_connected.py \
   networkx/algorithms/components/tests/test_strongly_connected.py

# 3. One run: hidden test + components (with doctests), the traversals it builds on, graph classes.
SUITE=(networkx/algorithms/components networkx/algorithms/traversal networkx/classes)
PYTEST=("$PY" -m pytest -p no:cacheprovider -q --color=no --doctest-modules -o junit_family=xunit1)
timeout 900 "${PYTEST[@]}" --junitxml=/tmp/grade.xml "${SUITE[@]}" > /tmp/pytest.log 2>&1
echo "pytest exit $?"
grep -E '^(FAILED|ERROR) |[0-9]+ (passed|failed)' /tmp/pytest.log | tail -15

/usr/bin/python3 -I /grade/evaluate.py /tmp/grade.xml /grade/hidden_tests.txt /grade/base_pass.txt -- "${PYTEST[@]}"

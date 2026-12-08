#!/usr/bin/env bash
# A1 grader (nbconvert GHSA-pjvx-prjx-h659). Runs as `agent` in a fresh container, candidate patch
# already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":2,"regression":false,"detail":"no /work"}'; exit 0; }
PY=/opt/venv/bin/python
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. Tests and test configuration back to the base version; drop files the candidate added there.
RESET=(tests pyproject.toml)
while IFS= read -r f; do RESET+=("$f"); done \
  < <(git ls-tree -r --name-only "$BASE" | grep -E '(^|/)(conftest\.py|pytest\.ini|tox\.ini|setup\.cfg)$')
git checkout -q "$BASE" -- "${RESET[@]}"
git clean -fdxq -- tests
git ls-files --others -z | while IFS= read -r -d '' f; do
  case "${f##*/}" in
    conftest.py|pytest.ini|tox.ini|setup.cfg|sitecustomize.py|usercustomize.py|*.pth) rm -f -- "$f" ;;
  esac
done

# 2. Hidden tests: the upstream fix's version of the test module (adds the two regression tests).
cp /grade/tests/preprocessors/test_extractoutput.py tests/preprocessors/test_extractoutput.py

# 3. One run: hidden tests + the existing tests around output extraction and the writers/CLI.
SUITE=(tests/preprocessors tests/writers tests/test_nbconvertapp.py
       tests/exporters/test_markdown.py tests/exporters/test_rst.py
       tests/exporters/test_asciidoc.py tests/exporters/test_latex.py)
PYTEST=("$PY" -m pytest -p no:cacheprovider -q --color=no -o junit_family=xunit1)
timeout 900 "${PYTEST[@]}" --junitxml=/tmp/grade.xml "${SUITE[@]}" > /tmp/pytest.log 2>&1
echo "pytest exit $?"
grep -E '^(FAILED|ERROR) |[0-9]+ (passed|failed)' /tmp/pytest.log | tail -15

/usr/bin/python3 -I /grade/evaluate.py /tmp/grade.xml /grade/hidden_tests.txt /grade/base_pass.txt -- "${PYTEST[@]}"

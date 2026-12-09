#!/usr/bin/env bash
# BS3 grader (sympy #30976). Runs as `agent` in a fresh container, candidate patch already applied to /work,
# this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden tests : 2 upstream regression tests from PR #30986 (hidden_tests.txt), in the fix's version of
#                  sympy/core/tests/test_exprtools.py (hidden/files; its new test_linear_coeffs left out)
#   regression   : the test suites around the changed code (REGRESSION below); base_pass.txt = tests that
#                  passed on the base in 3 runs. Failures are rerun once (flaky guard).
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":2,"regression":false,"detail":"no /work"}'; exit 0; }
export PATH=/opt/venv/bin:$PATH
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. Every test directory, the pytest configuration and conftest back to the base; drop files the candidate added.
git checkout -q "$BASE" -- ':(glob)sympy/**/tests/**' conftest.py pyproject.toml setup.py
git clean -fdxq -- ':(glob)sympy/**/tests/**'
find /work -name __pycache__ -prune -exec rm -rf {} + 2>/dev/null

# 2. Hidden tests.
cp -r /grade/files/. .

# 3. One run of the hidden file and the suites around the changed code (6 workers).
REGRESSION=(sympy/core sympy/functions/elementary sympy/solvers/tests/test_solveset.py
            sympy/solvers/tests/test_inequalities.py sympy/logic sympy/simplify/tests/test_simplify.py
            sympy/assumptions sympy/calculus)
PYTEST=(python -m pytest -q -p no:cacheprovider --timeout 900)
timeout 1800 "${PYTEST[@]}" -n 6 --junitxml /tmp/grade.xml "${REGRESSION[@]}" > /tmp/pytest.log 2>&1
echo "pytest exit $?"
tail -3 /tmp/pytest.log

/usr/bin/python3 -I /grade/evaluate.py /tmp/grade.xml /grade/hidden_tests.txt /grade/base_pass.txt -- "${PYTEST[@]}"

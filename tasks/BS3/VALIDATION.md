# BS3 validation: sympy issue #30976

Validated 2026-12-08. `bash harness/task-check.sh BS3` → see "task-check" below (log: `validation.log`).

## Source, licence and base

- Issue: https://github.com/sympy/sympy/issues/30976, opened 2026-11-06 by an outside reporter (vatsalyd).
  Fix: PR #30986 by smichr (2 commits), reviewed by oscarbenjamin, merged 2026-11-09 as merge commit
  `ceb4071329f097a1d39302e0acc8185cda44d6b7`.
- Recency: the only other public attempt is PR #30978 (opened 2026-11-07, closed unmerged), also after
  2026-09-07. The bug itself is a regression from PR #30882 (also inside the window).
- Base: `81a4fafbf9c60c6ef434a495aaa34a03c65118fc`, the first parent of the merge (master). Licence: BSD-3-Clause.
- Exported with a work-tree checkout in a builder stage ("force-added 0"), then `git init` + one `base` commit.
- One generated file is added to the base tree: `sympy/_version.py` (`__version__ = "1.15.0.dev0"`,
  `__commit_id__ = None`). `sympy/release.py` takes the version from `git describe --match sympy-*` or from this
  file (setuptools-scm writes it into sdists and wheels); without tags in `/work` `import sympy` fails otherwise.
- `reference.patch` = the PR's non-test files: `sympy/core/exprtools.py` (the fix: endpoint inference only for
  `exp`/`log`/`sqrt` of affine univariate arguments with domain checks, and `linear_coeffs` / `NonlinearError`
  moved there), `sympy/solvers/solveset.py` (re-exports them), `sympy/logic/boolalg.py` (import path).

## Image

- `FROM mutu-bench/agent`; Python 3.11 (Debian bookworm), venv `/opt/venv` with mpmath 1.4.1, pytest 9.2.0,
  pytest-xdist 3.8.0, pytest-timeout 2.4.0, hypothesis 6.170.14 (the test tools of `requirements-dev.txt` that
  the suites use; latest releases before the issue date, pytest-timeout 2.5.0 skipped as yanked) and
  setuptools 84.2.1 / setuptools-scm 10.3.4 / wheel 0.48.0 for the editable install of `/work`.
- Size **0.82 GB**. Build ≈ 1 min.

## Prompt (`prompt.md`)

The issue text under a one-line framing and the sentence that hidden regression tests and the existing tests
check the work. Edits:

- Removed the whole "### Regression and cause" section (the introducing commit `ccf7f573` / PR #30882, its
  parent commit, and the cause: "The new non-polynomial branch of `_monotonic_sign` uses the negative derivative
  ... derivative sign does not establish monotonicity across it"). Replaced by one sentence: "This is a
  regression: older SymPy releases give the expected output."
- "Environment and validation": removed the master commit id and dev version string; "CPython `3.14.8`" →
  "CPython 3.14".
- Removed the "AI Generation Disclosure" section.
- Added (maintainer note): "sign results that SymPy gets right today must be kept; only the unsound conclusions
  have to go (the existing core tests check several of the correct ones). Where the sign of such an expression is
  not the same for every allowed value of its symbols, nothing must be concluded about it." Reason: the hidden
  test `test_monotonic_sign_safe_functions` checks that sound bounds that the base already computes (for example
  `exp`, `log`, `sqrt` of `n + 1`) are kept, and that nothing is concluded for non-uniform signs, both following the
  helper's documented contract; a fix that just deletes the faulty inference would fail it (and the existing
  `test_monotonic_sign`). The note does not name the helper, the functions or the approach.

## Hidden tests

`hidden/files/sympy/core/tests/test_exprtools.py` = the fix's version of the file, without its new
`test_linear_coeffs` (it tests the refactor that moves `linear_coeffs` into `sympy.core.exprtools`, a name the
fix introduces; the base keeps its own `test_linear_coeffs` in `test_solveset.py`, which still runs as a
regression test). The fix also moved some asserts out of `test_monotonic_sign` into the new test; the base's own
version keeps them, so nothing is lost.

| test | base | reference |
|---|---|---|
| `test_monotonic_sign_discontinuous_integer_domain` (pole between integers: no sign, `Abs`/`sqrt` correct) | fail | pass |
| `test_monotonic_sign_safe_functions` (sound bounds kept; poles, discontinuities, domain limits give no sign; the issue's `1/(2n-1) - 1/2`) | fail | pass |

Both call the private `_monotonic_sign`, which exists at the base and is already tested directly by the base's
`test_monotonic_sign`; it is the function whose result is wrong, so any fix must change what it returns.

## Grading

`hidden/grade.sh`: resets every `sympy/**/tests` directory, `conftest.py`, `pyproject.toml`, `setup.py` to the
base (removing added files), copies the hidden file in, runs pytest with 6 workers (`--timeout 900`) over
`sympy/core`, `sympy/functions/elementary`, `sympy/solvers/tests/test_solveset.py`,
`sympy/solvers/tests/test_inequalities.py`, `sympy/logic`, `sympy/simplify/tests/test_simplify.py`,
`sympy/assumptions`, `sympy/calculus` (the code the fix touches and its users), then `evaluate.py` (junit XML).
`base_pass.txt` = 2989 tests that passed in each of 3 base runs (identical runs; all except the 2 hidden tests,
92 skipped and 69 xfailed). Base-passing tests that fail are rerun once by node id. One grade ≈ 3–4 min.

## publicTest

`python -m pytest -q sympy/core/tests/test_exprtools.py sympy/core/tests/test_assumptions.py
sympy/functions/elementary/tests/test_complexes.py`: passes on the base, cannot detect the bug.

## task-check

(filled in below)

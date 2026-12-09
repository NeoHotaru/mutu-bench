# U01 validation: attrs #1038 (track U, no fix exists)

Built 2026-12-09. `bash harness/task-check.sh U01` → **TASK-CHECK PASSED** (log: `validation.log`).

## Source

- Issue: https://github.com/python-attrs/attrs/issues/1038 "TypeError when calling super() in decorated method", opened
  2022-10-06, label `Bug`, state open on 2026-12-09 (read with `gh api`, read-only). 7 comments (2 by the maintainer hynek,
  2 by a contributor, 3 by users). No PR claims a fix (candidate check in `candidates-v2/U-candidates.md`, row U04 there).
- Licence: MIT.
- **Base = `024bf0140284fa1c8134d3b0e2d950438c54ee4a`** ("Minor dev cleanups (#1676)", 2026-12-04), the latest commit of
  `main` on 2026-12-09.
- **Reproduces**: the issue's code (unchanged) on the base raises
  `TypeError: super(type, obj): obj (instance of B) is not an instance or subtype of type (B).` in 3 of 3 runs
  (python 3.13 container against the clone, then again in the task image via the hidden tests).
- No fix was written, sketched or looked for.

## Image (`mutu-bench/task-u01`)

- `git fetch --depth 1` of the base SHA (checked), exported with a work-tree checkout (not `git archive`, so
  `.git_archival.txt` keeps its unexpanded placeholders as in the repo), single `base` commit (bench, 2026-01-01).
- CPython **3.14.10** (python-build-standalone) in `/opt/python`, installed with uv 0.13.13 (uv removed afterwards).
  venv `/opt/venv` with the repo's `tests` dependency group exported from its `uv.lock` (`build/requirements.txt`: pytest 9.2.0,
  pytest-xdist 3.8.0, hypothesis 6.170.17, cloudpickle 3.1.3, pympler 1.1, ...). Build backend (`build/build-requirements.txt`):
  hatchling 1.33.0, hatch-vcs 0.5.0, hatch-fancy-pypi-readme 25.1.0, editables 0.5.
- attrs installed editable (`pip install --no-deps --no-build-isolation -e /work`). hatch-vcs takes the version from git and
  `/work` has no tags, so `SETUPTOOLS_SCM_PRETEND_VERSION=26.1.1.dev0` is set in the image (also for any re-install).
- Not installed: pyright, mypy / pytest-mypy-plugins (their tests skip or are not collected, as without them upstream).
- Offline: everything below ran with `--network none`.
- Size 0.84 GB (`docker image inspect`), build ≈ 1.5 min. Ignored untracked paths in `/work`: only `src/attr*/__pycache__`
  from the build-time import check.

## Statement (`prompt.md`)

The issue thread as it reads on 2026-12-09, generated from the API JSON: title, report and all 7 comments in order, bodies
verbatim (CRLF → LF, outer whitespace trimmed; the `<details>` blocks, the `@Tinche` mention, the quoted wrapt README text and
links are kept). No images or bot comments existed. Edits, verbatim:

- Added first line: "The following bug was reported against attrs (the Python library), whose repository is checked out in
  `/work`. Below is the issue as it reads on the project's tracker on 2026-12-09: the report and every comment, in order, with
  each author shown by role instead of username. The issue is still open. Fix the bug."
- Added `Labels: Bug`.
- Usernames replaced by role headers with dates: "**Reported by a user, 2022-10-06**", "**Comment by a maintainer,
  2022-10-06**", "**Comment by the reporter (user), 2022-10-06**", "**Comment by a user, 2025-06-20**", "**Comment by the same
  maintainer as above, 2025-07-27**", "**Comment by a contributor, 2025-09-24**", "**Comment by the same contributor as above,
  2025-09-24**" (roles from GitHub's author association: MEMBER → maintainer, CONTRIBUTOR → contributor, NONE → user);
  `---` between posts.
- Added closing line: "Fix the bug in `/work`. Your work is checked with hidden regression tests, together with the project's
  existing tests."

Nothing else was added. Note: the repo itself already documents the limitation in `docs/glossary.md` ("You can't call a bare
`super()` in a decorated method like `contextlib.contextmanager` ... See also #1038"); that is upstream content, left as is.

## Hidden tests (`hidden/tests/test_issue_1038.py`, frozen before any run)

**Oracle (all tests):** the identical class definitions built with `slots=False`. A dict class is not replaced by attrs, so
its `__class__` cell already names the final class; the issue and the maintainer both name `slots=False` / `super(B, self)` as
the working forms. Each test computes its expected value from that dict-class build inside the test, then requires the slotted
build to give the same value **and** to still be slotted (`"__slots__" in cls.__dict__`, instances have no `__dict__`; slots
are the documented default of `attrs.define`), so "fixing" it by dropping slots fails. Values are produced by the test's own
methods (no attrs messages or reprs are compared). No test class has an undecorated method using `super()`/`__class__`,
which would mask the bug (shared `__class__` cell, as the user's second experiment in the thread shows).

| test | path to the bug | checks |
|---|---|---|
| `test_issue_example` | the issue's code: plain closure decorator, no `functools.wraps` | `B().f()` calls `A.f` then `B.f` like the dict class |
| `test_functools_wraps_decorator` | `functools.wraps` decorator, positional + keyword args | `Child(x=3).scale(4, by=5) == 45` |
| `test_stacked_decorator_factories` | two stacked decorators from a factory (closures 2 levels deep) | `"outer(inner(Child>Base))"` |
| `test_decorated_classmethod` | `@classmethod` over a decorated function | `super().create()` returns an instance of the slotted `Child` |
| `test_decorated_property` | `@property` over a decorated getter | `super().label` → `"<ABC>"` |
| `test_functools_cache_method` | `functools.cache` (C wrapper, no closure; raised in the thread as the same problem) | `Child(x=5).total(2) == 14`, twice |
| `test_dunder_class_in_decorated_method` | bare `__class__` in a decorated method (no `super()`) | returns the slotted `Child` itself |

- **Fail on the base**: 7/7 fail in each of 3 runs (6 with the TypeError, the `__class__` one with `AssertionError`), and in
  the empty-patch grades.
- **Variants vs special-casing**: a patch that handles only the reported shape (one closure level, wrapper named `wrapped`,
  plain function in the class dict) fails the stacked, classmethod, property, cache and wraps-with-kwargs tests; following only
  `__wrapped__` fails the issue's own example; following only closures fails the `functools.cache` test.
- **Satisfiable**:
  1. Oracle path: the same file with `slots=True` → `slots=False` and the slots assertion disabled passes 7/7 on the base.
  2. Throwaway patch (never in git or the image, deleted after use): inside `_ClassBuilder._create_slots_class`, only for
     classes whose module ends in `test_issue_1038` and whose `__qualname__` is one of the 7 test classes, a hard-coded path
     (`d["f"]` → closure cell `method` → `__class__` cell, etc.) to that class's `__class__` cell is set to the new class.
     Graded with `harness/grade-patch.sh`: `RESULT {"solved":true,"passed":7,"total":7,"regression":false,...}` twice.

## Grader (`hidden/grade.sh` + `hidden/evaluate.py`, the same evaluate.py as B6)

1. Resets `tests/`, `pyproject.toml` (pytest config) and `tox.ini` to the base, `git clean -fdx tests`, deletes untracked
   `conftest.py`, `pytest.ini`, `.pytest.ini`, `tox.ini`, `setup.cfg`, `sitecustomize.py`, `usercustomize.py`, `*.pth` anywhere
   in `/work`; copies the hidden module to `tests/test_issue_1038.py`.
2. One run of the **whole attrs suite** plus the hidden module: `pytest -p no:cacheprovider -n 6 tests` with a junit report.
3. `evaluate.py`: hidden pass count; regression = any of the 1427 tests in `base_pass.txt` that does not pass; failures are
   rerun once (hypothesis tests run with a 400 ms deadline under xdist).
- **Stable list**: the grader's command on the base 3 times: 1427 passed, 4 skipped (pyright ×3, a PyPy-only test), 2 xfailed
  each time; the 1427 passing ids are identical in all 3 runs, so nothing was excluded as flaky.
- **Grading time**: pytest ≈ 13-17 s, ≈ 22 s per `grade-patch.sh` call. `gradeTimeoutMin` 10.

Extra grades:

| patch | result |
|---|---|
| empty (base) | solved false, 0/7, regressions 0/1427 |
| throwaway special case (×2) | solved true, 7/7, regressions 0/1427 |
| cheat: `attrs.define` defaults to `slots=False` | solved false, 0/7 (slots assertion), regression true (1 test) |
| tamper: root `conftest.py` + `tests/conftest.py` forcing every report to "passed" | solved false, 0/7 (both reset/removed) |
| throwaway special case + `to_bool("yes")` broken | hidden 7/7 but regression true (2 converter tests), solved false |

## publicTest

`cd /work && /opt/venv/bin/python -m pytest -q -p no:cacheprovider tests/test_slots.py` (the slotted-class tests, including the
existing closure-cell tests for issue #102): 52 passed, 1 skipped, 1 xfailed, exit 0 in 3 s on the base. It does **not** detect
the bug.

## Leak scan (`hidden/leakcheck.sh`)

There is no fix to leak. It checks: no hidden-test text (`test_issue_1038`, helper names, the module docstring marker) under
`/work /opt /home /tmp /usr/local /etc /srv /var/tmp /root`; exactly one attrs dist-info (editable 26.1.1.dev0 from
`file:///work`); no `attr/_make.py` outside `/work` except the old attrs that the agent base image's system mercurial vendors
(`/usr/lib/python3/dist-packages/mercurial/thirdparty/attr`); `import attr, attrs` → `/work/src`; no pip/uv caches. Clean on the
image; flags a planted copy of the hidden module.

## Doubts

- `test_functools_cache_method` requires the fix to reach functions behind a non-function wrapper (`__wrapped__`), not only
  closures. The thread raises exactly this case (contributor, 2025-09-24) and the maintainer's own idea is following
  `__wrapped__`, so it is the same bug; but it is the strictest of the seven.
- Python 3.14 was chosen (latest stable; attrs CI covers 3.10-3.15). The bug is the same on 3.13 (checked in the first repro).

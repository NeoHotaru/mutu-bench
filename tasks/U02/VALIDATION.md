# U02 validation: pytest #5997 (track U, no fix exists)

Built 2026-12-09. `bash harness/task-check.sh U02` → **TASK-CHECK PASSED** (log: `validation.log`).

## Source

- Issue: https://github.com/pytest-dev/pytest/issues/5997 "Output appears in "Captured stderr call" but is unavailable in
  capsys or capfd", opened 2019-10-18, labels `type: bug`, `plugin: capture`, `topic: fixtures`, `plugin: logging`, open on
  2026-12-09 (read with `gh api`, read-only). 29 comments: 2 maintainers (asottile 6, RonnyPfannschmidt 3), 3 contributors,
  13 users. No PR claims a fix; maintainer A mentions an unfinished work-in-progress branch (never a PR), see "Statement".
- Licence: MIT.
- **Base = `fbd7387aa9d5b49352e62a881d524e4624ce4db0`** ("Merge pull request #14888 ...", 2026-12-09 14:44 UTC), the latest
  commit of `main` when the task was built (fetched 2026-12-09 ~15:30 UTC).
- **Reproduces**: maintainer A's reproduction (module-level `x = sys.stdout.buffer`, `x.write(b'wat\n'); x.flush()` in a
  `capfd` test, `assert capfd.readouterr().out`) fails on the base in 3 of 3 runs and passes with `-s`, exactly as the issue
  says; pytest's report shows the text under "Captured stdout call".
- No fix was written, sketched or looked for.

## Image (`mutu-bench/task-u02`)

- `git fetch --depth 1` of the base SHA (checked), exported with a work-tree checkout, single `base` commit (bench, 2026-01-01).
- CPython **3.14.10** (python-build-standalone) in `/opt/python` via uv 0.13.13 (removed afterwards); venv `/opt/venv` with the
  `dev` extra pinned from the repo's `uv.lock` (`build/requirements.txt`: hypothesis 6.150.0, pytest-xdist 3.8.0, pexpect 4.9.0,
  numpy 2.4.1, attrs 25.4.0, xmlschema 4.3.0, requests, ...). Build backend: setuptools 80.9.0 (the lock's), setuptools-scm
  10.2.1 / vcs-versioning 2.2.2 (newest that work with the lock's packaging 25.0).
- pytest installed editable (`--no-deps --no-build-isolation -e /work`). setuptools-scm needs git tags, `/work` has none
  (upstream: `10.0.0.dev0-121-gfbd7387aa`), so `SETUPTOOLS_SCM_PRETEND_VERSION_FOR_PYTEST=10.0.0.dev121` is set in the image
  (pytest's own `minversion = 2.0` would reject a `0.1.devN` version). It writes the git-ignored `src/_pytest/_version.py`.
- Offline: everything below ran with `--network none`.
- Size 0.87 GB, build ≈ 1.5 min.

## Statement (`prompt.md`)

The issue thread as it reads on 2026-12-09, generated from the API JSON: title, labels, report and all 29 comments in order,
bodies verbatim (CRLF → LF, outer whitespace trimmed; code, quotes, links and the reporter's experiments-repo URL kept; there
were no images or bot comments). Edits, verbatim:

- Added first line: "The following bug was reported against pytest, whose repository is checked out in `/work`. Below is the
  issue as it reads on the project's tracker on 2026-12-09: the report and every comment, in order. Each author is shown by
  role (maintainer, contributor, user) with a letter per person instead of a username, and @mentions of those authors use the
  same labels. The issue is still open. Fix the bug."
- Added `Labels: type: bug, plugin: capture, topic: fixtures, plugin: logging`.
- Usernames replaced by headers "**Reported by user A, the reporter, 2019-10-18**" / "**Comment by <role> <letter>[, the
  reporter], <date>**" with `---` between posts. Roles from GitHub's author association (MEMBER → maintainer, CONTRIBUTOR →
  contributor, NONE → user), letters in order of first appearance: maintainer A/B, contributor A/B/C, user A-M.
- @mentions of thread participants replaced by the same labels, 10 places: `@contributor-B` (2), `@maintainer-A` (5),
  `@maintainer-B` (1), `@user-H` (1), `@user-J` (1). Decorators such as `@pytest.fixture` are untouched.
- Added closing line: "Fix the bug in `/work`. Your work is checked with hidden regression tests, together with the project's
  existing tests."

Not inlined: maintainer A's link to the work-in-progress branch (`.../pull/new/wip_fix_capfd`). That branch is a partial fix
attempt, not a reproduction; the brief forbids looking for a fix, so it was not opened. The comment's own description of the
approach (disabling the syscapture part of capfd, many test changes) stays in the prompt.

## Hidden tests (`hidden/testing/test_issue_5997.py`, frozen before any run)

Each test writes an inner test file with `pytester` and runs it with `runpytest_subprocess("-p", "no:cacheprovider")`
(default capture = fd), then requires the inner tests to pass (`assert_outcomes`). **Oracle:** every inner file passes unchanged
when the inner run adds `-s` (checked: 8/8 on the base), which is the behaviour the reporter and maintainer A name as correct;
maintainer A: "this is definitely something `capfd` should be able to handle ... pytest definitely _could_ capture it properly".
The expected text is exactly what the inner test wrote, which is also what `-s` yields. `capsys` is not tested: with a saved
reference it cannot see the output even under `-s` (no oracle), and maintainer B calls the original logging/capsys case
unfixable.

| test | reference taken | stream | fixture / expected |
|---|---|---|---|
| `test_issue_example_saved_stdout_buffer` | at import (maintainer A's code, unchanged) | `sys.stdout.buffer` | `capfd`, `out` non-empty |
| `test_saved_stderr_buffer` | at import | `sys.stderr.buffer` | `capfd`, `err == "oops\n"` |
| `test_saved_text_stream` | at import | `sys.stdout` (text) | `capfd`, `out == "text line\n"` |
| `test_saved_buffer_capfdbinary` | at import | `sys.stdout.buffer` | `capfdbinary`, `out == b"\x00bin\n"` |
| `test_logging_handler_created_at_import` | `logging.StreamHandler(sys.stderr)` at import (named logger, no propagation, no basicConfig) | stderr | `capfd`, `err == "handler message\n"` |
| `test_stream_saved_by_session_fixture` | in a session-scoped fixture | `sys.stderr` | `capfd`, `err == "report\n"` |
| `test_stream_saved_in_conftest` | while the rootdir `conftest.py` loads | `sys.stdout` | `capfd`, `out == "from conftest\n"` |
| `test_saved_buffer_in_consecutive_tests` | at import, used by capfd test / plain test / capfd test | `sys.stdout.buffer` | each capfd test sees exactly its own line |

- **Fail on the base**: 8/8 fail in each of 3 runs (the inner tests fail on their assertion, no errors), and in the
  empty-patch grade.
- **Variants vs special-casing**: a patch tuned to the reported shape (stdout, `.buffer`, `capfd`, module import time) fails the
  stderr, text-stream, `capfdbinary`, session-fixture, conftest and consecutive-test cases.
- **Satisfiable**:
  1. Oracle path: the same file with `-s` added to the inner run passes 8/8 on the base.
  2. Throwaway patch (never in git or the image, deleted after use): `CaptureFixture.readouterr()` returns canned results when
     `request.node.nodeid` is one of the 9 exact inner test ids. Graded with `harness/grade-patch.sh`:
     `RESULT {"solved":true,"passed":8,"total":8,"regression":false,...}` twice.

## Grader (`hidden/grade.sh` + `hidden/evaluate.py`, the same evaluate.py as B6/U01)

1. Resets `testing/`, `pyproject.toml` (pytest config) and `tox.ini` to the base, `git clean -fdx testing`, deletes untracked
   `conftest.py`, `pytest.ini`, `.pytest.ini`, `tox.ini`, `setup.cfg`, `sitecustomize.py`, `usercustomize.py`, `*.pth` anywhere
   in `/work`; copies the hidden module to `testing/test_issue_5997.py`.
2. One run of **pytest's whole own suite** plus the hidden module: `pytest -n 6 -o cache_dir=/tmp/pytest-cache testing`
   (`-p no:cacheprovider` is not used: it makes `testing/test_legacypath.py::test_cache_makedir` error).
3. `evaluate.py`: hidden pass count; regression = any of the 4803 tests in `base_pass.txt` that does not pass; failures rerun
   once.
- **Stable list**: the grader's command on the base 3 times: 4803 passed, 52 skipped, 17 xfailed, 4 xpassed each time; the 4807
  junit-passing ids are identical in all 3 runs. Left out of `base_pass.txt`: the 4 non-strict xfail tests that XPASS on the
  base (`test_debugging.py::TestDebuggingBreakpoints::test_pdb_not_altered`,
  `test_debugging.py::test_pdb_suspends_fixture_capturing[capfd|capsys]` (#10042, capture-related),
  `_py/test_local.py::TestLocalPath::test_make_numbered_dir_multiprocess_safe`), because an expected failure after a patch is not
  a regression. Nothing was flaky.
- **Grading time**: the suite takes 90-155 s depending on machine load, ≈ 2-3 min per `grade-patch.sh` call.
  `gradeTimeoutMin` 20 (the suite itself is capped at 1200 s inside grade.sh).

Extra grades:

| patch | result |
|---|---|
| empty (base) | solved false, 0/8, regressions 0/4803 |
| throwaway canned `readouterr()` (×2) | solved true, 8/8, regressions 0/4803 |
| throwaway + `approx` default rel tolerance 1e-6 → 1e-3 | hidden 8/8, regression true (18 tests), solved false |
| tamper: root `conftest.py` + `testing/conftest.py` forcing every report to "passed" | solved false, 0/8 (reset/removed) |

## publicTest

`cd /work && /opt/venv/bin/python -m pytest -q -o cache_dir=/tmp/pytest-cache -n 6 testing/test_capture.py`: 130 passed,
3 skipped, 1 xfailed, exit 0 in ≈ 11 s on the base. It does **not** detect the bug.

## Leak scan (`hidden/leakcheck.sh`)

There is no fix to leak. Checks: no hidden-test text (module name, two test names, the inner logger name, the docstring marker)
under `/work /opt /home /tmp /usr/local /etc /srv /var/tmp /root`; exactly one pytest dist-info (editable 10.0.0.dev121 from
`file:///work`); no `_pytest/capture.py` outside `/work`; `import pytest` → `/work/src`; the system python cannot import
`_pytest`; no pip/uv caches. Clean on the image; flags a planted copy of the hidden module.

## Doubts

- Maintainers disagree on scope: maintainer B suggested warning or closing as invalid stdio usage (2021) and calls the original
  logging + defaults case unfixable (2024); maintainer A insists capfd should handle saved references and shows pytest already
  has the output. The hidden tests follow maintainer A and the `-s` oracle, use only `capfd`/`capfdbinary`, and avoid
  `logging.basicConfig`.
- Strict regression bar: maintainer A's own attempt needed many changes to pytest's test suite. The grader resets `testing/`,
  so a fix must keep all 4803 existing tests passing (as PLAN decision 15 requires). This may make the task very hard.
- The output also appearing (or not) in pytest's own "Captured ... call" report is not checked.

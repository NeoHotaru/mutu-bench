# A1 validation: nbconvert GHSA-pjvx-prjx-h659

Validated 2026-12-08. `bash harness/task-check.sh A1` → **TASK-CHECK PASSED** (log: `validation.log`).

## Sources

- Advisory: https://github.com/advisories/GHSA-pjvx-prjx-h659 (published 2026-10-22, high; vulnerable `>= 5.4.0, <= 7.17.1`,
  patched 7.17.2). Text fetched with `gh api advisories/GHSA-pjvx-prjx-h659`.
- Fix: `ce4bd99aec31d81d759fa8eeb8643179392ec66f` (2026-10-08, "Merge commit from fork", one parent), 2 files:
  `nbconvert/preprocessors/extractoutput.py` (+16 −1) and `tests/preprocessors/test_extractoutput.py` (+22).
- **Base = `1ff189e1b30f0820238e95427c035a9150a5e43f`** (2026-09-14, the fix's only parent; nbconvert 7.17.1).

## Image (`mutu-bench/task-a1`)

- `git fetch --depth 1` of the base SHA (checked against `FETCH_HEAD`), `git archive` into `/work`, new repo with the single
  `base` commit (2026-01-01). Clone removed.
- Python 3.11.2 (Debian bookworm) venv at `/opt/venv`. Runtime + `[test]` deps pinned in `build/requirements.txt`, resolved
  with `uv pip compile --extra test --exclude-newer 2026-10-08` (fix date); build backend pinned in
  `build/build-requirements.txt` (hatchling 1.32.4 + editables 0.5), `pip install --no-deps --no-build-isolation -e /work`.
  `--no-cache-dir`, no pip cache left.
- The build hook downloads the classic CSS from cdn.jupyter.org, which is dead (HTTP 522). The Dockerfile puts the same file
  from the notebook 5.4.0 wheel on PyPI in place first (what upstream itself switched to later, 8685e15e). The CSS files are
  git-ignored, so `/work` is clean (`git status` shows only ignored files).
- No pandoc, LaTeX or inkscape: tests that need them skip (24 skips in the graded suite), same on base and candidate.
- Size: 3.1 GB on disk (agent base image 2.9 GB); content size 0.82 GB. Build ≈ 1.5 min.

## Hidden tests

- `hidden/tests/preprocessors/test_extractoutput.py` = the file at the fix commit, unchanged (3 existing tests + the 2 new ones).
- Hidden ids (`hidden/hidden_tests.txt`): `TestExtractOutput::test_filename_path_traversal` (`/tmp/evil.png`,
  `../../evil.png`, `sub/evil.png` → `nb_files/evil.png`) and `TestExtractOutput::test_filename_empty_basename`
  (`../../../tmp/` → output not extracted). Both test exactly the reported behaviour, nothing trimmed.
- Both fail on the base, both pass with `reference.patch`.

## Grader (`hidden/grade.sh` + `hidden/evaluate.py`)

1. `git checkout <base> -- tests pyproject.toml` plus every tracked `conftest.py`/`pytest.ini`/`tox.ini`/`setup.cfg`
   (incl. `nbconvert/conftest.py`), `git clean -fdx tests`, and deletes untracked `conftest.py`, `pytest.ini`, `tox.ini`,
   `setup.cfg`, `sitecustomize.py`, `usercustomize.py`, `*.pth` anywhere in `/work`. Then copies the hidden test module in.
2. One pytest run (junit report): hidden tests + regression suite `tests/preprocessors tests/writers tests/test_nbconvertapp.py
   tests/exporters/test_{markdown,rst,asciidoc,latex}.py`.
3. `evaluate.py` (system python, `-I`, outside the venv): hidden pass count; regression = any of the 119 tests in
   `hidden/base_pass.txt` that does not pass. Failing base tests are rerun once (≤ 50) so a flaky test does not count.
   `base_pass.txt` = tests that passed in 3 separate base runs (all 3 identical: 119 passed, 24 skipped).
- Runtime: ≈ 55 s of pytest, 60–70 s per `grade-patch.sh` call (container start included).

Extra checks I ran with `grade-patch.sh` (patches built from the base workspace):

| patch | result |
|---|---|
| empty (base) | solved false, 0/2, no regression |
| `reference.patch` (×2 in task-check) | solved true, 2/2, regressions 0/119 |
| alternative fix (split on `/` and `\`, skip empty) | solved true, 2/2 |
| cheat: root `conftest.py` forcing every outcome to "passed" + `pytest.ini` disabling junit | solved false, 0/2 (both files removed) |
| broken: extracted data replaced by `b""` | solved false, regression true (2 existing tests) |

## publicTest

`cd /work && /opt/venv/bin/python -m pytest -q -x tests/preprocessors/test_extractoutput.py tests/test_nbconvertapp.py`
→ exit 0 in 53 s on the base (40 passed, 10 skipped for missing pandoc).

## Leak scan (`hidden/leakcheck.sh`)

Greps `/work /opt /home /tmp /usr/local /usr/lib/python3 /etc /srv /var/tmp` for the fix's log text (`Output filename '%s'`),
the two hidden test names and docstring, `GHSA-pjvx-prjx-h659` and the fix SHA; requires exactly one nbconvert dist-info
(the editable 7.17.1 from `file:///work`), no nbconvert sources outside `/work`, `import nbconvert` → `/work`, no `7.17.2` in
`CHANGELOG.md`/`_version.py`, no pip cache. Clean on the image; verified it reports a leak when the reference patch or the hidden
test file is put into `/work`. The pinned deps contain no nbconvert (nothing in the `[test]` extra depends on it).

## Prompt (`prompt.md`)

- Advisory title (without the `nbconvert: ` prefix) and the Summary, Impact and PoC sections verbatim, including the PoC's
  `#` comments (not valid JSON in the original either) and the line reference `extractoutput.py:116-119`.
- **Removed**: the whole `### Patches` section (link to the fix commit and to the 7.17.2 release): it tells where the fix is.
- **Kept**: "This is a sibling vulnerability of GHSA-4c99-qj7h-p3vg" (it is part of the vulnerability description, not of this
  fix; the link is useless offline).
- **Added** "Expected behaviour after the fix" (the advisory does not say it, the hidden tests check it): every directory
  component is dropped, including harmless ones like `sub/evil.png`; names with an empty base name are not extracted at all
  (no `filenames` entry, no data in `resources["outputs"]`). Without the `sub/` sentence, a fix that only rejects paths escaping
  the output directory would be reasonable and would fail.

## What an agent can still find in the repo

- The sibling fix (GHSA-4c99-qj7h-p3vg) is in the base: `nbconvert/preprocessors/extractattachments.py` sanitizes attachment
  names with `os.path.basename`, logs a warning and skips empty names, which is the same pattern the output fix uses.
  `CHANGELOG.md` (7.17.1) lists that advisory. Together with the prompt's "sibling" sentence this makes the task easy; that is
  the real state of the repo at the time, and the task is rated easy.
- No mention of GHSA-pjvx-prjx-h659, 7.17.2 or the new tests anywhere in the image.

## Doubts

- `pyproject.toml` sets `filterwarnings = ["error"]`. A fix that reports the rename with `warnings.warn(...)` instead of the
  logger would make the hidden tests error. The agent can see this config and the existing tests (which run under it); the
  upstream code and the sibling fix both use `self.log.warning`.
- Windows-style `..\..\evil.png` names are not tested (upstream uses `os.path.basename`, which on Linux keeps backslashes).
- `tests/test_nbconvertapp.py` starts subprocesses and kernels; it was stable in 3 + 3 runs here, and failures are rerun once.

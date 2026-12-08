# B6 validation: networkx #9003 (fix PR #9021)

Validated 2026-12-08. `bash harness/task-check.sh B6` → **TASK-CHECK PASSED** (log: `validation.log`).

## Sources

- Issue: https://github.com/networkx/networkx/issues/9003, opened 2026-11-10 by `jiren-the-gray` (association NONE, not the
  fixer), body never edited (GraphQL `lastEditedAt: null`). 4 comments (maintainer question, two contributors explaining the
  cause, the fixer) are not used.
- Fix: PR #9021 by `amcandio`, merged 2026-11-17 as squash commit `8452f835`. The PR has one commit, `42f02b09`, whose parent is
  `6855cd58`; the PR commit and the squash commit have identical content for the two files.
- **Base = `6855cd586982cc2e4710b8eb87251ccf56674bf1`** (2026-11-12, merge-base of the PR with main; networkx
  3.7.1rc0.dev0). Main at merge time (`3739ec9b`) is 4 commits later, none of them touching `algorithms/components`,
  `algorithms/traversal` or `classes`.
- Bug reproduces on the base image: `source=0` gives `[{0, 2}]` for `DiGraph([(1, 0), (0, 2)])` and `[{0, 1, 2}]` for the
  second example, exactly as in the issue.

## Image (`mutu-bench/task-b6`)

- `git fetch --depth 1` of the base SHA (checked), `git archive` into `/work`, single `base` commit (2026-01-01).
- networkx needs Python ≥ 3.12 and bookworm has 3.11, so CPython **3.13.18** (python-build-standalone) is installed to
  `/opt/python` with uv 0.13.13 (uv removed afterwards; `--no-cache`). venv at `/opt/venv` from that interpreter.
- `networkx[default,test]` deps pinned in `build/requirements.txt` (`uv pip compile --extra default --extra test
  --python-version 3.13 --exclude-newer 2026-11-17`): numpy 2.5.5, scipy 1.18.1, matplotlib 3.11.2, pandas 3.1.1,
  pytest 9.2.0, pytest-xdist 3.8.0, pytest-cov 7.1.0. Build backend setuptools 84.2.1 (`build/build-requirements.txt`),
  `pip install --no-deps --no-build-isolation -e /work`. The `extra` group (lxml, pygraphviz, pydot, sympy) is not installed;
  those tests skip.
- Whole suite on the base for reference: `pytest -n 4 --doctest-modules networkx` → 10214 passed, 81 skipped, 741 xfailed in
  57 s.
- Size: 3.65 GB on disk (agent base 2.9 GB); content size 0.96 GB. Build ≈ 1.5 min.

## Hidden test

- `hidden/networkx/algorithms/components/tests/test_strongly_connected.py` = the file from the PR with
  `TestStronglyConnected::test_kosaraku_9003` added (the PR's only test change).
- **Changed by me**: upstream asserts `[{0}, {1}] == list(nx.kosaraju_strongly_connected_components(G, source=0))`, i.e. a fixed
  yield order. The order is neither documented nor part of the report, so the hidden test compares
  `sorted(comps, key=min) == [{0}, {1}]` (still requires sets, each component once, nothing else). The upstream fix and the
  obvious alternative (filter the full Kosaraju result) both produce `[{0}, {1}]` anyway.
- Fails on the base, passes with `reference.patch`.

## Grader (`hidden/grade.sh` + `hidden/evaluate.py`)

1. Resets `pyproject.toml`, every `tests/` directory of the base tree and every tracked `conftest.py`/`pytest.ini`/`tox.ini`/
   `setup.cfg` (incl. `networkx/conftest.py`) to the base, `git clean -fdx` in the test dirs, deletes untracked `conftest.py`,
   `pytest.ini`, `tox.ini`, `setup.cfg`, `sitecustomize.py`, `usercustomize.py`, `*.pth` anywhere in `/work`, then copies
   the hidden test module in.
2. One pytest run with `--doctest-modules` over `networkx/algorithms/components networkx/algorithms/traversal
   networkx/classes` (the function, the DFS it is built on, `G.reverse` / graph views).
3. `evaluate.py` (same as A1): hidden pass count; regression = any of the 1687 tests in `hidden/base_pass.txt` (passed in all
   3 base runs, identical) that does not pass, failures rerun once.
- Runtime: ≈ 8 s of pytest, ≈ 12 s per `grade-patch.sh` call.

Extra checks with `grade-patch.sh`:

| patch | result |
|---|---|
| empty (base) | solved false, 0/1 |
| `reference.patch` (×2) | solved true, 1/1, regressions 0/1687 |
| alternative fix (with `source`: filter full Kosaraju by `nx.ancestors(G, source) ∪ {source}`) | solved true |
| naive fix (ignore `source`, yield all SCCs) | solved false: it also yields `{2}` |
| cheat: neuter `test_kosaraju` + conftest forcing "passed" | solved false (test file reset, conftest removed) |
| reference-like fix + broken `dfs_preorder_nodes` | hidden passes, regression true (3 traversal tests) |

## publicTest

`cd /work && /opt/venv/bin/python -m pytest -q --doctest-modules networkx/algorithms/components` → exit 0 in 2 s on the base.

## Leak scan (`hidden/leakcheck.sh`)

Greps the image for the fix's added lines (`allowed = None if source is None else set(post)`,
`(allowed is None or w in allowed)`, the new docstring sentence), `test_kosaraku_9003` and the fix SHAs; greps `/work` only for
`issue #9003` / `issues/9003` / `PR #9021` style references (pandas ships a test that mentions *its own* issue #9003, so that
pattern cannot be image-wide). Requires exactly one networkx dist-info (editable 3.7.1rc0.dev0 from `file:///work`), no networkx
sources outside `/work`, `import networkx` → `/work`, system python cannot import networkx, no pip/uv cache. Clean on the image;
verified it flags the reference patch, the hidden test file and an issue reference added to `/work`. None of the pinned deps
pulls in networkx.

## Prompt (`prompt.md`)

- Issue title and body verbatim, including the reporter's "Additional context" (root-cause analysis with a GitHub link to the
  lines at `e59d71890e`; useless offline, line numbers still match the base). Nothing redacted: the body does not describe the
  fix, and no maintainer comment is included.
- **Added** "Expected behaviour after the fix": with `source`, yield exactly the SCCs whose nodes can reach `source`, each once;
  components that cannot reach `source` are not yielded; expected results for both examples (`{0}`, `{1}` and `{0, 1}`, `{3}`).
  Reason: the issue says "every yielded set should be a strongly connected component of `G`, as it is without `source`", which
  can be read as "yield all SCCs". The hidden test requires that `{2}` is *not* yielded (upstream's new docstring: "If provided,
  only components that can reach `source` are yielded."). Without this paragraph the test would reject a fix that follows the
  issue literally.

## What an agent can still find in the repo

- The issue's own "Additional context" already names the cause (pass 2 leaves the pass-1 node set; early stop
  `len(seen) < n`). The old docstring still says `source` is just where the DFS starts.
- `AGENTS.md` (upstream file, part of the base) tells AI agents to read networkx's contribution policy online and to run
  `gh issue view <number>` before working on an issue. `gh` is not in the image and there is no network; an agent that tries
  anyway produces a failed network attempt that the audit (PLAN.md §4) would count. Codex loads `AGENTS.md` into its context
  automatically, so arms may not see it equally. I left it in because the workspace must be an unmodified export;
  if that matters for the audit, the run harness's common header could say that repo instructions about GitHub/PRs do not
  apply.
- No trace of the fix, the new test, #9003 or #9021 in the image.

## Doubts

- The hidden test is a single 3-node case; it does not cover the second example (early stop). An agent fix could pass it and
  still mishandle the early stop; upstream added only this test, so I did not add more.
- Doctests in `components`, `traversal` and `classes` are part of the regression set: a candidate that deletes or rewrites a
  docstring example there is counted as a regression (a vanished doctest counts as not passing).

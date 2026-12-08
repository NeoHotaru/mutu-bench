# F10 validation: grafana/k6 PR #6360 (`--scenario`)

Validated 2026-12-08. `bash harness/task-check.sh F10` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-f10)
image size: 1.09 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":5,"regression":false,"detail":"hidden 0/5 passed; regressions 0/220"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":5,"total":5,"regression":false,"detail":"hidden 5/5 passed; regressions 0/220; upstream versions of the config-layer tests used"}
ok    reference passes (run 1)
ok    reference passes (run 2)
publicTest on base: exit 0 in 32 s
TASK-CHECK PASSED
```

Reference graded 3 more times by hand: identical (5/5, 0/220) each time.

## Source and base

- PR: https://github.com/grafana/k6/pull/6360 by inancgumus (maintainer), opened 2026-08-31, merged 2026-09-11 as
  squash commit `92eff844`; reviews: changes requested once, then two approvals. 5 commits. Closes issues #5792
  (same author, 2026-04) and #2780 (2022). Licence AGPL-3.0.
- **Base = `7debc9f7f1b82cd47653f664aa58187e702c102a`** ("Add `--once` to run a script once (#6338)"), the merge base
  of the PR with master; the PR builds on `--once`. The squash commit's parent `94ad439c` (candidate file) is 12
  commits later (lint fixes, usage reports, browser, deps); the PR's diff is the same against both.
- `reference.patch` = `git diff 7debc9f7 f7ccea64` without `*_test.go`: `internal/cmd/{config,options,test_load}.go`
  and the new `internal/cmd/scenarios.go`, +186/-28. The PR has no docs or generated files.
- `/work` = `git archive` of the base, one `base` commit. Three tracked upstream files match the repo's own
  `.gitignore` (`vendor/github.com/mccutchen/go-httpbin/v2/httpbin/static/{index,forms-post}.html.tmpl`, which the
  tests embed, and `packaging/awscli-key.gpg`); a plain `git add -A` would leave them out of the commit, so they are
  added with `-f` and the base commit holds the complete tree (found because the grader's reset of `vendor/` deleted
  them on a first attempt).

## Image (`mutu-bench/task-f10`)

- Go **1.25.12** (the repo's `toolchain` line) copied from the official `golang:1.25.12-bookworm` image (pinned by
  digest) to `/opt/go`; `GOTOOLCHAIN=local`, `GOPROXY=off`, `GOFLAGS=-mod=vendor` (all dependencies are vendored in
  the repo).
- Warm build cache: `go build ./...`, `go test -run '^$' ./...`; the base k6 binary installed to `/opt/gopath/bin/k6`
  (for agents who want to try a script by hand).
- On the base, `go test ./internal/cmd/...` passes: 220 top-level tests, identical in 3 runs, ≈ 28 s.
- Size: 1.09 GB content (4.4 GB on disk incl. the agent base). Build ≈ 2.5 min.

## Prompt (`prompt.md`)

The PR description is a behaviour spec with example script and console output; the prompt keeps its "How does it
work?" part almost verbatim under "Expected behaviour".

Removed: the "What?/Why?" headings (merged into a two-sentence intro), "> [!NOTE] Tested with `cloud run` on real
cloud runs ✅", the "Related PR(s)/Issue(s)" section (Closes #5792, #2780, builds on #6338, related #5791, part of
#5732).

Added:
- Intro: "It takes a comma-separated list of scenario names (`--scenario=ui,api`) and works with `k6 run`,
  `k6 cloud run` (including `--local-execution`) and `k6 archive`." (summarises the PR's examples and flag help).
- "Details the checks rely on":
  - the shortcut warning format for several options and layers: "one warning per layer that sets any of them, in the
    layer order `config`, `script`, `environment`, listing the dropped options in the order `vus, duration,
    iterations, stages`, for example `--scenario overrode vus, duration, iterations, stages in "script"
    configuration`. A layer that sets `stages` at all (even `stages: []`) counts." The PR shows only the one-option
    form; the base's `--once` already warns exactly like this (`--once overrode … in "…" configuration`).
  - "The thresholds of excluded scenarios are still parsed and validated like every other threshold before they are
    skipped: an invalid one makes the run fail with the invalid-configuration exit code unless `--no-thresholds` is
    set. The skipped-thresholds warning is printed once, with the skipped names sorted and joined by `; `."
    (tested by `TestScenarioThresholdValidation` and `TestRunScenarios`; not in the PR text).
  - "Every error above is a configuration error: k6 exits with the invalid-configuration exit code
    (`exitcodes.InvalidConfig`, 104)."

## Hidden tests and grading

- Hidden: the PR's new `internal/cmd/tests/cmd_scenarios_test.go` (package `tests`, black-box: runs `k6 run`,
  `k6 archive`, `k6 cloud run` against a local mock cloud in-process), 5 tests: `TestScenariosFilterArchive` (local
  archive and cloud upload keep the selected scenarios, remaining thresholds, no shortcuts; replay runs without
  `--scenario` and without the warning), `TestRunScenarios` (selection, both warnings, one skipped-thresholds
  warning), `TestScenarioThresholdValidation`, `TestRunScenariosOnce`, `TestRunRejectsEmptyScenarios`. All 5 compile
  on the base and fail there (unknown flag); all pass with the reference.
- Dropped: `internal/cmd/scenarios_test.go` (`TestSelectScenarios`, `TestGetOptionsScenarioShortcuts`,
  `TestDropScenarioThresholds`): unit tests of the unexported `selectScenarios`, `dropScenarioShortcuts`,
  `dropScenarioThresholds`, `readConfigLayers` the PR introduces. Their behaviour (missing-scenario errors, CLI
  shortcut conflicts) is in the prompt but has no hidden test; the end-to-end tests cover selection, shortcut
  dropping, thresholds, archive, cloud and `--once`.
- The PR also edits `internal/cmd/config_consolidation_test.go` and `internal/cmd/once_test.go` only to follow the new
  unexported signature `getConsolidatedConfig(gs, cliConf, fileConf, envConf, runnerOpts, flags)` (+ `readConfigLayers`).
- `grade.sh`:
  1. Restores every `*_test.go` and `testdata/` path of the base, `go.mod`, `go.sum` and `vendor/` (`git clean -fdx`
     there), deletes test files the candidate added, copies the hidden file in.
  2. Config-layer tests: the base versions of the two files above call the unexported `getConsolidatedConfig`. If
     Orchestrator decision 2026-12-08: both files are removed for every candidate and their 8 tests (`layer_tests.txt`)
     are not counted, so the regression check does not depend on the design. (The builder first fell back to the
     PR's versions, then to none, only when they failed to compile.)
  3. One `go test -count=1 -json ./internal/cmd/...`; `evaluate.py` (same as F12): hidden 5; regression = any of the
     220 tests in `base_pass.txt` (passing in all 3 base runs) that does not pass after one rerun; packages whose test
     binary does not build are not counted as regressions.
- Runtime ≈ 45 s per `grade-patch.sh`. `gradeTimeoutMin` 25.

## publicTest

`cd /work && go test -count=1 ./internal/cmd/...` → exit 0 in 32 s on the base. The existing CLI tests (including
the `--once` end-to-end tests the new ones are modelled on); they cannot detect the missing flag.

## Leak scan (`hidden/leakcheck.sh`)

- Image-wide: the new function names (`dropScenarioShortcuts`, `selectScenarios`, `dropScenarioThresholds`,
  `checkScenarioConflicts`, `readConfigLayers`), the new messages (`--scenario overrode`, `--scenario skipped
  thresholds`, `requires at least one scenario name`, `--scenario cannot be combined`), the flag help text, hidden
  test names and the `scenariosScript` constant, the PR title. None exists in the base (also checked: no
  `--scenario` in `release notes/`, `docs/`, `openspec/`; the later `release notes/v2.3.0.md` that mentions it is not
  in the base).
- No k6 module in any module cache except the `.info` Go writes for the workspace's own commit when installing k6
  from `/work`; no other `internal/cmd/once.go`; `/opt/gopath/bin/k6` must report the base commit.
- Verified it fires on the applied reference patch and on a planted `go.k6.io/k6/v2/@v/v2.1.0.zip`. Clean image:
  `leakcheck F10: clean`.

## Residual hints an arm could find

- `internal/cmd/once.go` (`--once`, the PR this one builds on) has the conflict check, layer-shortcut dropping and
  warning format to mirror; `internal/cmd/tests/cmd_once_test.go` shows the end-to-end test helpers. Natural route.
- `AGENTS.md` / `CLAUDE.md` in the repo are the project's general contributor notes (present upstream at the base).

## Doubts

- The PR description is very complete (exact messages), so the statement is long and precise; the difficulty is in
  the config-layer ordering (shortcut dropping before consolidation, selection after it, threshold validation before
  skipping) and in archive/cloud paths.
- 3 of the PR's 8 new test functions are dropped (unit tests of unexported helpers).

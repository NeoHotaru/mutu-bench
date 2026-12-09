# BS7 validation: hugo issue #15590

Validated 2026-12-08. `bash harness/task-check.sh BS7` → **TASK-CHECK PASSED** (log: `validation.log`).

## Source, licence and base

- Issue: https://github.com/gohugoio/hugo/issues/15590, opened 2026-11-14 by an outside reporter (willfaught).
  Fix: PR #15637 by bep (one commit), opened 2026-11-24, squash-merged 2026-11-25 as
  `4918c1cf7f584a1515c2f53efab99c13fdd32f8e`.
- Recency: two earlier community PRs for the same issue exist, #15591 and #15592 (both opened 2026-11-14, closed
  unmerged). Both are after 2026-09-07, so they do not break the recency rule.
- Base: `7f0b4416ba85844078be57903eec62f61b5ddeb5`, the parent of `4918c1cf` (master, v0.171.0-DEV).
  Licence: Apache-2.0.
- Exported with a work-tree checkout ("force-added 0"), `git init` + one `base` commit.
- `reference.patch` = the 2 non-test files: `tpl/tplimpl/templatestore.go` (+151/−36: a suffix-only template is
  stored once per media type of the configured output formats with that suffix; copies counted once for
  unused-template reporting and dependency tracking; plain-text parsing only if all formats are plain text) and
  `tpl/tplimpl/templatedescriptor.go` (+6: special purpose templates are selected by output format only).

## Image

- `FROM mutu-bench/agent`; Go **1.27.5** copied from `golang:1.27.5-bookworm` (pinned by digest; go.mod says
  `go 1.27.0`, upstream CI tests with 1.27.x). `GOPATH=/opt/gopath`, `GOCACHE=/opt/gocache`, `GOTOOLCHAIN=local`,
  `GOFLAGS=-mod=mod`; `go mod download && go mod verify` at build time, then `GOPROXY=off`.
- Warm start: `go build ./...`, one run of `go test ./tpl/... ./hugolib/...` (the graded packages), `go install .`
  (`hugo` on PATH). The first version also compiled the tests of every package (`go test -run '^$' ./...`): that
  build cache was 15 GB (image 3.92 GB content / 22.8 GB disk), so it was dropped; agents compile other packages'
  tests on demand.
- Size **1.75 GB** content, 8.24 GB disk usage (build cache 2.6 GB). Build ≈ 7 min with cached lower layers
  (first full build 26 min on the loaded host).
- Offline: every grading run uses `--network none`. Tests that need the network fail on the base and are not in
  the baseline: `TestVimeoShortcode` (tpl/tplimpl), `TestGitInfoFromGitModule*` (3) and `TestModulePrivateRepo`
  (hugolib).

## Prompt (`prompt.md`)

The issue text unchanged (title, version block, description, reproduction script, expected/actual output) under
a one-line framing and the sentence on hidden regression tests. Added "Maintainer notes" (all from the PR
description or needed by hidden tests the issue does not spell out):

- "The same applies to every template without an output format in its file name (for example `home.xml`,
  `list.xml`, `section.xml`, `baseof.xml`, partials): it must be usable by every configured output format whose
  media type has that suffix, and a template that names the output format (`home.rss.xml`, `baseof.rss.xml`)
  still wins over it. This must also hold when templates are edited while the server is running (rebuilds), and
  such a template counts as used (`--printUnusedTemplates`) when any of those formats uses it."
- "Special purpose templates (the sitemap, the sitemap index and `robots.txt`) must not be replaced by such a
  template: a user's `all.xml` or `all.txt` (or `home.xml`, `list.xml`, ...) must not render `sitemap.xml` or
  `robots.txt` (today a user's `all.txt` renders `robots.txt`). A user's `layouts/sitemap.xml` or
  `layouts/robots.txt` still overrides them." (The PR description: "Before this, a user provided `all.txt` would
  render `robots.txt`, and with the above change, `all.xml` would render the sitemap." The `all` case of a hidden
  test fails on the base for the `robots.txt` part only.)

Nothing was removed: the issue names no location or fix. The PR's description of the mechanism ("store a copy of
such a template for each media type ...", "only the first copy is registered by path") is not in the prompt.

## Hidden tests

The fix's versions of `tpl/tplimpl/templatestore_integration_test.go` and `hugolib/rebuild_test.go`
(`hidden/files`), base files plus the PR's new tests. On the base:

| test | base | reference |
|---|---|---|
| tplimpl `TestTemplatesBySuffixWithOutputFormatsSharingSuffix` | fail | pass |
| tplimpl `TestTemplatesBySuffixDoesNotOverrideSpecialPurposeTemplates` (subtests home, list pass on base; all fails: `all.txt` renders robots.txt) | fail | pass |
| tplimpl `TestTemplatesBySuffixUnusedTemplates` (fails on base because `home.xml` is not used for RSS) | fail | pass |
| tplimpl `TestTemplatesBySuffixExistsWhenFirstCopyIsRejected` | fail | pass |
| hugolib `TestRebuildBaseofSharedSuffix` | fail | pass |
| hugolib `TestRebuildLayoutSharedSuffix` | fail | pass |
| tplimpl `TestTemplatesBySuffixOutputFormatSpecificWins` | pass | pass (guard, in base_pass) |
| tplimpl `TestTemplatesSpecialPurposeOverrides` | pass | pass (guard) |
| tplimpl `TestTemplatesBySuffixIsPlainTextMismatch` | pass | pass (guard) |

The tests build sites from txtar-style file sets and compare output (plus `UnusedTemplates()`, a public method of
the template store that the base already has). No names introduced by the fix are used.

## Grading

`hidden/grade.sh`: restores every `*_test.go` and `testdata/` of the base (removing added ones), `go.mod`,
`go.sum`; copies the hidden files in; one `go test -count=1 -json ./tpl/... ./hugolib/...`; `evaluate.py` counts
top-level tests and subtests. `base_pass.txt` = 1914 tests/subtests that passed in each of 3 base runs with the
hidden files present (identical lists). Base-passing tests that fail are rerun once per top-level test. One grade
≈ 5 min on the loaded host.

## publicTest

`go test -count=1 -skip TestVimeoShortcode ./tpl/tplimpl/` (the template store's package; `TestVimeoShortcode`
needs the network). Passes on the base; it cannot detect the bug.

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-bs7)
image size: 1.75 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"hidden 0/6 passed; regressions 0/1914"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":6,"total":6,"regression":false,"detail":"hidden 6/6 passed; regressions 0/1914"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":6,"total":6,"regression":false,"detail":"hidden 6/6 passed; regressions 0/1914"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 5 s
ok  	github.com/gohugoio/hugo/tpl/tplimpl	1.200s
TASK-CHECK PASSED
```

A third reference grade (`grade-patch.sh`, before task-check): solved 6/6, 0 regressions, 4 min 44 s.

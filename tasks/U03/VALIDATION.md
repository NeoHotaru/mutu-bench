# U03 validation: kustomize #4845 (track U, no fix exists)

Built 2026-12-09 (started by one builder whose process crashed; finished and re-verified by a second builder, who re-ran
every check below on the final image). `bash harness/task-check.sh U03` → **TASK-CHECK PASSED** (log: `validation.log`).

## Source

- Issue: https://github.com/kubernetes-sigs/kustomize/issues/4845 "Double quotes removed from strings", opened 2022-11-01,
  labels `kind/bug`, `triage/accepted`, state open on 2026-12-09 (read with `gh api`, read-only). 16 comments: 1 by a
  kustomize maintainer (KnVerey, who triaged it: "although we agree with the behaviour being undesirable, the universal fix
  isn't obvious or simple"), 15 by users. No PR claims a fix (candidate check in `candidates-v2/U-candidates.md`).
- Licence: Apache-2.0.
- **Base = `046e4a1610746b2c8223985b1190463f56c9f2f7`** (committed 2026-11-25), which `gh api .../commits/master` still
  returned as the head of `master` on 2026-12-09.
- The bug still reproduces at the base with the issue's own files (`kustomize build` in the final image, offline):

  ```
  apiVersion: v1
  data:
    key: ${placeholder}
  kind: ConfigMap
  metadata:
    name: example-config-map
    namespace: example
  ```

## Image (`build/Dockerfile`)

`mutu-bench/agent` + Go 1.27.1 (the toolchain `go.work` names; tarball checked by sha256) in `/usr/local/go`. `/work` is the
base exported with a work-tree checkout, then one commit (author `bench`, fixed date), no remote, no history. Every module
dependency of the workspace is in the module cache (`/home/agent/go`, `GOPROXY=off`, `GOSUMDB=off`, `GOTOOLCHAIN=local`).
The CLI is installed (`kustomize`, version `(devel)`) and the tests of every module the grader runs are pre-built (cmd/config's
`e2e` package is only compiled: its `TestMain` needs docker and panics without it, at the base too).

Fixed while finishing: the warm-up (`go mod download` per module) adds lines to the tracked `go.work.sum`, so the first image
had a dirty `/work`. The warm-up step now restores the file and asserts `git status --porcelain` is empty; task-check prints
no "workspace not clean" note. Go re-adds those `go.work.sum` lines offline when needed, which is harmless for grading.

- Size: 7.76 GB in `docker images` (task-check reports 1.96 GB). Rebuild of the warm-up layer: 6 min 25 s (the Go and source
  layers were cached from the first build).
- No other copy of the kustomize modules is in the image (no `sigs.k8s.io/kustomize*` in the module cache); `go list -m`
  resolves `api`, `kyaml` and `kustomize/v5` to `/work/...` (checked by `leakcheck.sh`).

## Statement (`prompt.md`)

The issue thread as it reads on 2026-12-09, generated from the API JSON: title, labels, report and all 16 comments in order,
bodies verbatim (CRLF → LF, outer whitespace trimmed; code, quotes and links kept). Edits, verbatim:

- Added first line: "The following bug was reported against kustomize (kubernetes-sigs/kustomize, the Kubernetes
  configuration customization tool), whose repository is checked out in `/work`. Below is the issue as it reads on the
  project's tracker on 2026-12-09: the report and every comment, in order. Each author is shown by role (maintainer,
  contributor, user) with a letter per person instead of a username, and @mentions of those authors use the same labels. The
  issue is still open. Fix the bug."
- Added `Labels: kind/bug, triage/accepted`.
- Usernames replaced by headers "**Reported by user A, the reporter, 2022-11-01**" / "**Comment by <role> <letter>, <date>**"
  with `---` between posts; letters in order of first appearance: maintainer A, users A–M. Roles from GitHub's author
  association (NONE → user), with one override: KnVerey's association is `CONTRIBUTOR`, but they are a kustomize maintainer
  who triaged this issue (`/triage accepted`), so they are "maintainer A".
- @mentions of thread participants replaced by the same labels, 2 places: `@maintainer-A` (1), `@user-J` (1).
- Removed the 4 HTML comments of the issue template (`<!-- Please read this page ... -->`, `<!-- Feel free to skip ... -->`,
  `<!-- A clear and concise description ... -->`, `<!-- We cannot figure out ... -->`; invisible on GitHub) and collapsed the
  blank lines they left.
- Added closing line: "Fix the bug in `/work`. Your work is checked with hidden regression tests, together with the project's
  existing tests."

Nothing needed inlining: there are no playground links, gists or images. Links to related issues (#4146, #3412, #3485), to an
issue comment and a Stack Overflow answer about block scalars (the workaround is shown with code in the same comment), to the
yq install page and to a flux discussion stay as text. The `/triage accepted` line is the maintainer's own text and stays.

## Hidden tests (`hidden/api/krusty/issue4845_test.go`, 6 tests, unchanged since the first builder froze them)

Each test builds an in-memory kustomization with `krusty.MakeKustomizer(...).Run` (public API), then compares two paths:

- **actual** = build, then substitute the placeholders in the build output text (the reporter's post-processing; users E and J do it
  with envsubst);
- **oracle** = substitute in the input files first, then build. This is the path that already works (user L in the thread:
  "If you can apply the substitution on the manifest text _before_ you input it to Kustomize then you're good"), and it
  matches the reporter's expected output: the value stays a string. Every test first asserts that the oracle value is the
  expected string (`oracle broken` otherwise); that never fired at the base (3 runs).

Both outputs are parsed the way kubectl does (`sigs.k8s.io/yaml`) and the typed values at the checked paths are compared,
so double quotes, single quotes, key order or any other formatting a fix chooses all pass; only "the value is still a
string after substitution" is required.

| Test | Input | Checked |
|---|---|---|
| `TestIssue4845Example` | the issue's two files unchanged (namespace transformer); also checks the unsubstituted value is `${placeholder}` | `data.key` = "12345" |
| `TestIssue4845SingleQuotes` | `'${FEATURE_ENABLED}'` (the report says "double and/or single quotes") | "true" stays a string, not a bool |
| `TestIssue4845DeploymentFields` | Deployment annotation, flow-sequence `args`, env `value`, with `namePrefix` and `labels` | three values: "1234567", "8080", "42" |
| `TestIssue4845PatchValue` | the quoted value is added by a strategic merge patch | `data.ratio` = "3.5" |
| `TestIssue4845Replacement` | a quoted ConfigMap value copied by `replacements` into a Service annotation written plain (user F: "The same problem exists in `replacements`. I need to take a string value and put it in an `annotation`"; user K: the type "should be known purely by the `source`") | source and target = "1234567" |
| `TestIssue4845PlainWordPlaceholder` | sed-style placeholders without `${}` in a ConfigMap and a Secret `stringData` | "42", "5432" |

A patch that special-cases the reported example (ConfigMap data only, or only `${...}` values) fails the Deployment, patch,
replacement and plain-word variants. At the base all 6 fail in 3/3 runs, each with "build-then-substitute gives float64/bool
..., substitute-then-build gives string ..." (log in `validation.log`).

The replacement target is written plain on purpose. I considered quoting it (so that a fix keeping each node's own style
would also pass) and kept the original: the thread asks for exactly this case, so a fix that leaves it plain does not fix
what users F and H report.

## Satisfiability and the solved path

No fix exists and none was written. Throwaway check (offline, kept only in the builder's scratch directory, never in git or
the image, deleted afterwards): `api/resmap/reswrangler.go` `AsYaml` re-quotes the exact 8 placeholder tokens of the hidden
inputs (`": TOKEN\n"` → `": \"TOKEN\"\n"`, `"- TOKEN\n"` → `"- \"TOKEN\"\n"`) and nothing else. With it all 6 hidden tests
pass, and `bash harness/grade-patch.sh U03 <that patch>` printed
`RESULT {"solved":true,"passed":6,"total":6,"regression":false,"detail":"hidden 6/6 passed; regressions 0/3321"}` in 60 s
(no other benchmark container running), so the grader's solved path is exercised.

## Regression check (`hidden/grade.sh`, `hidden/evaluate_go.py`)

`grade.sh` restores every test file, testdata directory and test-helper package to the base, removes test files the
candidate added, copies in the hidden test, then runs `go test -count=1 -p 6 -json ./...` in `api`, `kyaml`, `kustomize`,
`plugin/builtin` and `cmd/config` (the whole Go test suite of the repo's modules that runs offline). `evaluate_go.py` sets
`regression` if any test of `base_pass.txt` minus `excluded.txt` does not pass; failures are rerun once (up to 60) first.

- **Stable list**: 3 base runs by the first builder (same command, offline): 3357 passed, 29 failed, 45 skipped, identical in
  all 3 runs; I recomputed the intersection of the 3 recorded outputs and it equals `base_pass.txt` (3357 ids). The 29 always
  fail offline (remote git/HTTP loaders, localizer remote roots, remote OpenAPI schemas, `TestAddManagedbyLabel`) and are not listed. A 4th base run is task-check's base grading on the final image:
  `regressions 0/3321`.
- **Excluded (36 ids, `excluded.txt`)**: tests that pass at the base and assert output in which a string the test's own YAML
  input writes in quotes (`"x"`, `'x'`, or inside a YAML flow sequence `["x"]`) is printed without them. A fix that keeps
  the quotes must change that output, so these cannot count as regressions. Each id was found by one of three throwaway,
  base-only methods and then read in the source:
  - **A** (first builder; 23 kept): test-side detector in the kusttest harness (`AssertActualEqualsExpectedWithTweak`)
    comparing the quoted string scalars of the input files with the plain scalars of the build output. I re-ran it in a
    stricter form (value never written plain anywhere in the inputs): 20 of the 24 drafts confirmed directly. The other 4
    were read by hand: `TestLongLineBreaks` (`'short_string'`/`"short_string"` → `short_string`) and `TestPatchesInOneFile`
    (`- "--logtostderr"` → `- --logtostderr`) confirmed; `TestReplacementTransformerServiceNamespaceUrlUsingRegex`
    confirmed for another reason (method B); **`TestPluginEnvironment` removed**: a false positive (it builds on the real
    disk, so the detector walked YAML files across the whole container; the test's inputs contain no quotes).
  - **B** (log-only detector in `Resource.AsYAML`, all tests of api, plugin/builtin and kustomize): a node the input wrote
    in quotes reaches the output with its value changed by a patch, transformer or replacement, and is printed plain:
    `TestIssue1251_Patches_Local/_Overlayed/_ProdVsDev` (`dnsPolicy: "None"` patched to `ClusterFirst`),
    `TestOrderOfAccumulatedComponent` + its subtest `components_are_applied_before_replacements_transformer_applied`
    (`value: "$(PLACEHOLDER)"` replaced), `TestNamespaceTransformer_UnsetOnlyTrue` (`namespace: ""` set to `test`), and
    `TestReplacementTransformerServiceNamespaceUrlUsingRegex` (`value: "d1.app1"` rewritten by a regex replacement).
  - **C** (static scan of test sources outside `api/krusty`: quoted string in an input literal, plain in a later expected
    literal): `TestApplySmPatchShouldOutputPrimitiveListItemsInCorrectOrder` + its 4 subtests that run (patch
    `finalizers: ["foo"]` → `- foo`), `TestLabelTransformer` (`quotedFruit: "peach"` → `quotedFruit: peach`),
    `TestPatchJson6902TransformerFromYamlFile` (YAML ops `value: ["arg1", "arg2", "arg3"]` → `- arg1`).

  Deliberately **not** excluded (they stay regression tests): output pinned from JSON-syntax input (JSON documents and JSON
  patches, whose strings are always quoted: `TestPatchTransformerJson`, `TestPatchJson6902TransformerFromJsonFile`,
  `filters/patchjson6902::TestSomething`, ...); nodes that kustomize itself creates in quoted style, which users never wrote
  (generator options, List expansion, prefix/suffix/previous-name bookkeeping: `TestGeneratorOptionsWithBases`,
  `TestListToIndividualResources`, `TestPrefixTransformer`, `TestSuffixTransformer`, accumulator `TestNameReference*`,
  `TestResourceStorePreviousId`, `TestSliceFromPatches`); a fix should not add quotes the input did not have. Every other
  detector or scan hit was a false positive on reading (values that need quotes anyway, quotes only in expected JSON, error
  messages, hash encodings, the localizer copying patch files).
- Grading time: 60 s warm (the throwaway grade above). `gradeTimeoutMin` = 15: a candidate patch in `kyaml` rebuilds every
  module's tests, which takes a few minutes more; the grader's own per-module `timeout 900` only matters for hanging tests.

## publicTest

`cd /work/api && go test -count=1 ./krusty/ ./resmap/ ./resource/ -skip '^(TestAddManagedbyLabel|...|TestRemoteLoad_RemoteProtocols)$'`:
the existing tests around the build output path, minus the 7 there that fail in every offline base run (among the 29 above). Exit 0 at the base in 26 s. It does not detect the bug (no existing test checks that quotes survive); a
quote-keeping fix will instead make some of the excluded tests in these packages fail, which the agent can see and judge.

## Leak scan (`hidden/leakcheck.sh`)

Greps `/work`, `/home`, `/tmp`, `/opt`, `/usr/local`, `/root`, `/etc`, `/srv`, `/var/tmp` for hidden-test and grader-check
markers; looks for any other copy of the kustomize sources; checks the git history and that the Go workspace resolves the
kustomize modules to `/work`. Clean in 35 s; with a copy of the hidden test planted in `/tmp` it reports the leak.

## Changes to the first builder's draft

Dockerfile (`go.work.sum` restore + clean-tree assertion, plugin/builtin and cmd/config tests pre-built), `excluded.txt`
(24 → 36 ids: 1 false positive removed, 13 added, methods recorded per line), `publicTest` (skips the 7 offline failures; the
draft exited 1 at the base), `gradeTimeoutMin` 25 → 15, new `leakcheck.sh`, `prompt.md`, this file, `task.json` notes. The
hidden tests, `grade.sh` logic, `evaluate_go.py` and `base_pass.txt` are unchanged.

## Doubts

- The three exclusion methods are heuristics. A quote-keeping fix could still break an existing test that pins stripping
  in a form none of them saw (for example a package-level table with complex values). The grader reruns failures once but
  cannot tell such a case from a real regression.
- The task is hard by design: the maintainer says the universal fix is not obvious, and a fix must keep quotes the user
  wrote through patches, transformers and replacements without adding quotes to the many values kustomize prints plain
  today (3321 tests guard that).

## task-check output

```
task-check U03  2026-12-09T17:16:26Z
ok    LF line endings
ok    image builds (mutu-bench/task-u03)
image size: 1.96 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"hidden 0/6 passed; regressions 0/3321"}
ok    base fails hidden tests
note  no reference fix: Open issue, no fix exists; each hidden test compares build-then-substitute with its oracle substitute-then-build inside the test (the oracle checked to give strings at the base), and a throwaway patch that re-quotes only the tests' exact placeholder tokens grades solved:true.
publicTest on base: exit 0 in 27 s
TASK-CHECK PASSED
```

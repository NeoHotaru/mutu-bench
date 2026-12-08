# F12 validation: gofiber/fiber PR #4800 (RedirectSensitiveHeaders)

Validated 2026-12-08. `bash harness/task-check.sh F12` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-f12)
image size: 1.08 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":12,"regression":false,"detail":"hidden 0/12 passed; regressions 0/144"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":12,"total":12,"regression":false,"detail":"hidden 12/12 passed; regressions 0/575; base transport/core tests left out (do not compile against the candidate)"}
ok    reference passes (run 1)
ok    reference passes (run 2)
publicTest on base: exit 0 in 22 s
TASK-CHECK PASSED
```

Reference graded 3 more times by hand: identical `solved: true`, 12/12, 0/575 each time.

## Source and base

- PR: https://github.com/gofiber/fiber/pull/4800 by gaby (maintainer), opened 2026-10-25, merged 2026-10-26 with a
  merge commit (`185b579f`), 6 reviews, 19 commits (17 authored "Claude", the PR body links a Claude Code session).
  No linked issue. Licence MIT.
- **Base = `f6b465f535492d10683e53ca91172b72df45a69b`**, the merge base of the PR branch (head `21e7223f`) with main
  (main when the PR was opened). The merge commit's first parent `ede8ca09` is 17 commits later (SendFile/byte-range
  fixes and a fasthttp bump in `go.mod`); none of them touches `client/`, `middleware/proxy/` or the redirect code.
- `reference.patch` = `git diff f6b465f5 21e7223f` without `*_test.go` and `docs/`: 9 files, +180/-62
  (`client/{client,core,request,transport}.go`, `internal/crosshost/crosshost.go`,
  `middleware/proxy/{headers,proxy,redirect,security}.go`).
- `/work` = `git archive` of the base, one `base` commit (bench, 2026-01-01).

## Image (`mutu-bench/task-f12`)

- Go **1.26.11** copied from the official `golang:1.26-bookworm` image (pinned by digest) to `/opt/go` (go.mod says
  `go 1.26.0`; upstream CI tests 1.26.x and 1.27.x). `GOTOOLCHAIN=local`, `GOPROXY=off`, `GOSUMDB=off`.
- `go mod download` + `go list -deps -test ./...` with network at build time into `GOMODCACHE=/opt/gopath/pkg/mod`;
  the repo's `go.sum` is complete for that and stays unmodified (checked: workspace clean).
- Warm `GOCACHE=/opt/gocache`: `go build ./...` and `go test -run '^$' ./...` (every test binary compiled).
- On the base, `go test ./client/... ./middleware/proxy/... ./internal/...` passes (618 top-level tests, 3 runs
  identical, ≈ 21 s).
- Size: 1.08 GB content (4.12 GB on disk incl. the agent base; Go 270 MB, module cache 179 MB, build cache 427 MB).
  Build ≈ 3.5 min.

## Prompt (`prompt.md`)

Rewritten from the PR description as a feature request.

Removed:
- The whole `internal/crosshost` bullet (`HeaderNames`, `NewHeaderNames`, `CopyNames`/`NormalizeNames` history,
  `Strip`, `fieldname.DelSet`, "the proxy and the client share them").
- "Normalized and copied when the policy is installed" in its original form (restated, see below), "built in a fresh
  slice before the request goroutine starts, so it survives the request being released and reused".
- Both "Behavior change" bullets (the client now removes the built-in set case-insensitively; a retried request
  restarts a redirect chain from the request as sent, `redirectPlan`, `requestBackup`). Their tests only exist as
  tests of unexported code and are dropped (below), so the prompt does not ask for them.
- The benchmarks, docs/changelog checklist, "API Longevity" (unexported `redirectOptions` parameter), type-of-change
  and commit list, the Claude Code link.

Kept: motivation (an application cannot name its own credentials such as `X-Api-Key`), the four places the option
lives, "changes nothing until it is set", the proxy boundary (scheme, host or port) vs the client boundary (host),
default `nil`, "the effective list is the client's joined with the request's", "`Client.DoRedirects` uses the
client's list", "`Client.Reset` and `Request.Reset` clear them", "An empty list in `Config` leaves the request's own
names alone, as the other `Config` fields do".

Added (facts the hidden tests check that the description does not state or states only for internal types):
- The built-in header list (`Authorization`, `Proxy-Authorization`, `Proxy-Authenticate`, `WWW-Authenticate`,
  `Cookie`, `Cookie2`), taken from the PR's own `DoRedirects` doc comment.
- The Go signatures of the four methods and the `Config` field (the PR names them without signatures).
- Name handling: setters trim, drop blanks, copy; a call replaces; no names / only blanks clears; getters return
  `nil` or a copy (the PR says this of `crosshost.HeaderNames`: "trimming them and dropping blanks").
- "Names match case-insensitively, and a listed header is removed whatever case it is stored under (also when header
  normalizing is disabled and the same header is present under several spellings)" (the PR's field doc says
  "Names match case-insensitively"; the spelling part is tested).
- "Like the built-in set, a header dropped on one hop stays dropped for the rest of the chain … The handler's own
  request keeps its headers." and, for the client, "the request the caller built keeps them too" (tested; same
  behaviour as the existing built-in set).
- "The list is normalized and copied together with `AllowedSchemes` whenever a policy is installed
  (`WithSecurityPolicy`) or resolved". The hidden test calls the existing unexported `normalizePolicy` (present on the
  base, where it copies `AllowedSchemes`), so the prompt points at "together with `AllowedSchemes`" without naming it.

## Hidden tests and grading

Hidden files: the PR's versions of `client/client_test.go`, `client/request_test.go`, `client/helper_test.go`,
`middleware/proxy/security_test.go`, `middleware/proxy/proxy_test.go`, plus the **base** versions of
`client/core_test.go` and `client/transport_test.go` (regression only).

Hidden tests (12, `hidden_tests.txt`, all fail on the base because the packages do not compile without the new API,
all pass with the reference):

| package | test |
|---|---|
| client | `TestClient_RedirectSensitiveHeaders` (subtest "the list" only), `TestClientResetClearsState` (PR adds one line), `Test_Set_Config_To_Request` (PR adds two subtests), `Test_Request_RedirectSensitiveHeaders`, `Test_Request_RedirectSensitiveHeaders_EndToEnd` |
| proxy | `Test_Security_DefaultSecurityPolicy_RedirectSensitiveHeadersIsEmpty`, `Test_Security_NormalizePolicy_RedirectSensitiveHeaders`, `Test_Security_WithSecurityPolicy_CopiesRedirectSensitiveHeaders`, `Test_Security_FollowRedirects_StripsRedirectSensitiveHeaders`, `Test_Security_FollowRedirects_RedirectSensitiveHeadersStayGone`, `Test_Security_FollowRedirects_RedirectSensitiveHeadersWhateverTheirCase`, `Test_Proxy_DoRedirects_DropsListedHeadersOffTheOrigin` |

Kept as a regression guard, not hidden: `Test_Proxy_DoRedirects_ForwardsUnlistedHeadersOffTheOrigin` (new in the PR,
but it passes on the base: it checks the existing behaviour with nothing listed).

**Dropped** (they call unexported names the PR introduced; rewriting them against public behaviour is not faithful):
- `internal/crosshost/crosshost_test.go` (`Test_NewHeaderNames`, `Test_HeaderNames_Join`, `Test_Strip`): unit tests of
  the new internal helpers.
- `client/core_test.go`: `Test_Core_RedirectSensitiveHeadersSurviveRequestReuse`, `Test_Core_RetryRestartsRedirects`,
  `Test_Core_RedirectSensitiveHeadersConcurrentSet`: mock transports implementing the unexported
  `DoRedirects(req, resp, *redirectOptions)` and reading `opts.sensitiveHeaders`. The retry test needs a transport
  that fails mid-chain, which the public API cannot inject.
- `client/transport_test.go`: `TestDoRedirectsWithClient_DropsBuiltInHeadersWhateverTheirCase`,
  `TestDoRedirectsWithClient_DropsListedHeadersCrossHost`, `TestClient_DoRedirects_DropsClientListedHeaders` (call
  `doRedirectsWithClient(…, &redirectOptions{…}, …)` and stubs), and the PR's signature updates of the existing
  transport/core tests (`maxRedirects int` → `*redirectOptions`).
- `client_test.go` subtest "the options for a request carry the client's and the request's names together"
  (`redirectOptionsFor`, `opts.maxRedirects`, `crosshost.HeaderNames`); its behaviour (client + request names
  together) is still covered end to end by `Test_Request_RedirectSensitiveHeaders_EndToEnd`.
- `Benchmark_Client_Request_RetryRedirects` (benchmark).

`grade.sh`:
1. Restores every `*_test.go` and `testdata/` path of the base, deletes test files the candidate added, restores
   `go.mod`/`go.sum`, copies the seven hidden files in.
2. The base `client/core_test.go` and `client/transport_test.go` mock the unexported transport interface. Any
   implementation that threads the names through it (the reference does) breaks their compilation. Orchestrator
   decision 2026-12-08: the two files are removed for every candidate and their 42 tests are not counted
   (`transport_core_tests.txt`), so the regression check does not depend on the design. (The builder first removed
   them only when they failed to compile.)
3. One `go test -count=1 -json ./client/... ./middleware/proxy/... ./internal/...`.
4. `evaluate.py`: hidden = 12 top-level tests; regression = any of the 617 tests in `base_pass.txt` (passing in all 3
   base runs, minus the two modified hidden tests, plus the guard) that does not pass after one rerun. Tests of a
   package whose test binary does not build are not counted as regressions (every hidden test is in such a package,
   so the task is unsolved anyway); that is why the base shows "0/144".
- Runtime ≈ 35 s per `grade-patch.sh`. `gradeTimeoutMin` 25.

## publicTest

`cd /work && go test -count=1 ./client/... ./middleware/proxy/...` → exit 0 in 22 s on the base. The existing tests of
the two packages; they cannot detect the missing feature.

## Leak scan (`hidden/leakcheck.sh`)

- Image-wide: `RedirectSensitiveHeaders`, `redirectOptionsFor`, `NewHeaderNames`, `requestBackup`, `redirectPlan`,
  `requireNameList`, `startRedirectServer`, `serveOffOriginChain`, `followRecordingPolicy`,
  `DropsListedHeadersOffTheOrigin`, the PR title. None exists in the base.
- No Fiber module in the module cache. The only allowed download-cache entry is the `.info` file Go writes for the
  workspace's own commit (`v3.0.0-20260101000000-<bench commit>`; checked: its hash is `/work`'s single commit). No
  other copy of `middleware/proxy/redirect.go`.
- Verified it fires on the applied reference patch, on the hidden files, and on a planted
  `cache/download/github.com/gofiber/fiber/v3/@v/v3.0.1.zip`. Clean image: `leakcheck F12: clean`.

## Residual hints an arm could find

- `internal/crosshost` already exists on the base (the built-in `SensitiveHeaders` list) and `fieldname.DelSet` is
  how the proxy already deletes headers case-insensitively; both are the natural route.
- `docs/` describes the existing redirect behaviour; nothing about the new option.

## Doubts

- 9 of the PR's 20 new test functions (and one subtest) are dropped (one more is a regression guard), and with them the PR's two ride-along client
  fixes; the task is the feature itself.
- Regression coverage of the client transport tests depends on the candidate's internal design (see grading step 2).
- The PR was largely written by an AI assistant (Claude Code), reviewed by maintainers.

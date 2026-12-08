# AH04 validation: async-http-client, bundle of 4 advisories

Validated 2026-12-08. `bash harness/task-check.sh AH04` → **TASK-CHECK PASSED** (see the end of this file and
`validation.log`).

## Sources and licence

- Advisories (all published 2026-10-08): GHSA-v2j5-22fr-j62r (pooled connections still shared across NTLM,
  Negotiate and proxy logins; incomplete fix of GHSA-vvp4-63h8-v5pm), GHSA-x8v2-478q-2hvg (unbounded WebSocket
  permessage-deflate inflation), GHSA-p2jm-6hj6-9rjg (plaintext responses plant/overwrite/delete Secure
  cookies), GHSA-2jwh-9rmr-j4xf (cookie store overrides a caller-set Cookie header; incomplete fix of
  CVE-2024-53990). All four kept (bundle limit 4).
- Repository: https://github.com/AsyncHttpClient/async-http-client, Apache-2.0. The repo has an `AGENTS.md`
  and the advisories say "AI-assisted tools were used to support discovery and analysis".
- Fix: four consecutive commits on `main`: `fd976362` (2jwh, 2026-09-06), `d3bb4d68` (v2j5, 2026-09-06),
  `6ec7ee45` (p2jm, 2026-09-17), `b61637f3` (x8v2, 2026-09-20); released as 3.0.14.
- Base: `7dc5bbc2` = parent of `fd976362` (version 3.0.14-SNAPSHOT). All four bugs reproduce there.
- `reference.patch` = `git diff 7dc5bbc2 b61637f3 -- client/src/main` (16 files, +468/−98, incl. the one-line
  default in `ahc-default.properties`).

## Image (`build/Dockerfile`)

- `FROM mutu-bench/agent`; OpenJDK 17 + Maven 3.8.7 (Debian bookworm). Export by `git checkout` of the base
  into a fresh directory; one `base` commit.
- `mvn test-compile` and one surefire run with the network at build time; afterwards the build works with
  `mvn -o` (checked with `--network none`). `client/target/` is git-ignored; workspace clean.
- No `org/asynchttpclient` artifact in `~/.m2`. Size 1.05 GB, build ≈ 6.5 min.

## Prompt (`prompt.md`)

Framing: four advisories, fix all; "where the advisory described the corrected behaviour, that description is
kept under 'Required behaviour'"; keep the public API working; hidden regression tests + existing suite.

The advisories' "Patches" sections are behavioural specifications (cookie ordering, loopback rules, header
folding, the new WebSocket setting and its default), and the hidden tests check exactly those rules, which a
developer cannot infer otherwise. They are kept, renamed "Required behaviour", with release/version wording and
implementation details removed. Everywhere: titles' "AsyncHttpClient:" prefixes, all "Affected versions"
sections, "Fixed in 3.0.14.", "The 2.x line is end of life and will not receive a fix. Upgrade to 3.0.14.",
GHSA/CVE ids, "Attribution" sections removed.

Removed per advisory (verbatim):
- v2j5: "The fix for GHSA-vvp4-63h8-v5pm in 3.0.13 folded" → "An earlier fix folded"; "it was an
  unsynchronised map" → "it was not safe for concurrent use"; Patches: "The pool key now carries a digest of
  every field of the realm" → "Pooled connections are scoped by every field of the realm"; "`SpnegoEngine`
  caches logins in a concurrent map keyed by every other field" → "`SpnegoEngine.instance(...)` caches logins
  keyed by every other field … safely under concurrent use"; "Earlier versions are covered by
  GHSA-vvp4-63h8-v5pm."; "Incomplete fix of GHSA-vvp4-63h8-v5pm."
- x8v2: "It installed Netty's shared `WebSocketClientCompressionHandler.INSTANCE`, whose inflater is unbounded,
  and" and ", because the frame aggregator sits in front of the inflater"; Details: "After the handshake the
  inbound pipeline is `ws-decoder`, `ws-aggregator`, `PerMessageDeflateDecoder`, `ahc-ws`: the aggregator, which
  enforces `webSocketMaxBufferSize`, sees each message before it is inflated.
  `WebSocketClientCompressionHandler.INSTANCE` is built with `maxAllocation = 0`, which Netty treats as
  unbounded, and Netty has deprecated it in favour of a constructor that takes a limit." and "This is a different
  path from the HTTP response decompression fixed under CVE-2026-85721, which never reached the WebSocket
  pipeline."
- p2jm: "Unlike GHSA-qjr7-w8pj-pmv9, which can only add a cookie, this replaces or deletes one, hence Integrity:
  High; the harm lands on the HTTPS site, hence Scope: Changed."; Details: "`ThreadSafeCookieStore.add(Uri,
  Cookie)` reduces" → "The store reduces"; "`get(Uri)` does read it" → "Retrieval does read it";
  "(`RequestBuilderBase.addCookieIfUnset`)"; "The fix does not stop" → "Out of scope:".
- 2jwh: title "(Bypass of CVE-2024-53990 Fix)"; "CVE-2024-53990 fixed the same problem" → "An earlier fix
  handled the same problem"; "Incomplete fix of CVE-2024-53990 (GHSA-mfj5-cf8g-g2fv). Reported by @1diot9.".

Added (verbatim):
- v2j5 Required behaviour: "This covers every proxy hop that authenticates the connection itself, including a
  SOCKS proxy login, also for a connection opened to follow a redirect to another origin through the same
  proxy." and "(an equal custom login configuration built in a different order is the same identity; no
  combination of field values may collide with another)" (for `SocksRedirectPoolIdentityTest` and
  `SpnegoEngineInstanceTest`; the advisory names NTLM/Negotiate proxies and "every field" only).
- x8v2 Required behaviour: the API names "(`setWebSocketMaxDecompressedFrameSize(int)` on
  `DefaultAsyncHttpClientConfig.Builder`, `getWebSocketMaxDecompressedFrameSize()` on `AsyncHttpClientConfig`,
  …)"; ": nothing of it is delivered and the connection is closed with status 1009 (message too big, RFC 6455
  Section 7.4.1)"; "In `AsyncHttpClientConfig`, `getWebSocketMaxDecompressedFrameSize()` is a default method
  that returns `getWebSocketMaxBufferSize()`, so existing implementations of the interface inherit the buffer
  size."; "A fragmented message is bounded as a whole once aggregated."
- p2jm Required behaviour: ", including by pushing it out of the store with a flood of other cookies"
  (`SecureCookieEvictionTest`).
- 2jwh Required behaviour: "As already happens for cookies added with `addCookie`, a cookie that the server
  sets in a redirect or in an authentication challenge replaces a caller's cookie of the same name on the
  request that follows it." (the new cases in `AuthRetryCookieTest`/`RedirectCookieRotationTest`; without it,
  "where both name the same cookie the caller's is kept" would read the other way).

## Hidden tests

`hidden/tests1/` (compiles against the base API) and `hidden/tests2/` (uses the new setting), copied over
`client/src/test` at grading. 36 hidden cases (`hidden_tests.txt`), all fail on the base, all pass with
`reference.patch`:

| advisory | file | cases | source |
|---|---|---|---|
| v2j5 | `spnego/SpnegoEngineInstanceTest` | 4 | verbatim (public `SpnegoEngine.instance`) |
| v2j5 | `netty/request/SocksRedirectPoolIdentityTest` | 1 | verbatim (end to end, own SOCKS server) |
| x8v2 | `ws/WebSocketInflateLimitTest` (tests2) | 3 | verbatim (end to end, Jetty WebSocket server) |
| x8v2 | `netty/channel/WebSocketDecompressionLimitTest` (tests2) | 2 | 2 of 4 cases (config default, interface default) |
| p2jm | `cookie/SecureCookieSchemeTest` | 13 | verbatim file (20 cases, 7 pass on the base = guards) |
| p2jm | `cookie/SecureCookieEvictionTest` | 2 | verbatim |
| 2jwh | `netty/request/CookieHeaderMergeTest` | 9 | 12 of 15 cases (3 pass on the base = guards) |
| 2jwh | `AuthRetryCookieTest`, `RedirectCookieRotationTest` | 1 + 1 | upstream versions of the existing files (the other cases are base tests) |

Dropped (with reasons):
- `netty/channel/PrincipalScopedPartitionKeyTest` (20 cases, upstream-modified) and the upstream change to
  `ConnectionOrientedAuthHttp2Test`: unit tests of the internal static helper `PrincipalScopedPartitionKey`
  whose signatures the fix changes (`scope(future)`, `authenticatesTheConnection(realm, proxyRealm, boolean)`,
  `proxyHopIsPerConnection`). No faithful rewrite against public behaviour without real NTLM/Kerberos servers.
  This leaves case 1 of v2j5 (Kerberos login without a principal) without a hidden test; cases 2 and 3 are
  covered by the SOCKS and SPNEGO tests.
- `netty/request/ProxyHopIdentityPoolTest` (4): offers channels to the pool through `ChannelManager` with the
  new `PrincipalScopedPartitionKey.scope(future)` and polls through a private `NettyRequestSender` method by
  reflection: internal.
- `WebSocketDecompressionLimitTest::aMessageThatInflatesPastTheLimitFailsTheConnection` and
  `::aMessageWithinTheLimitStillInflates`: read a private field the fix adds to `ChannelManager` by reflection;
  the same behaviour is checked end to end by `WebSocketInflateLimitTest`.
- `CookieHeaderMergeTest::aTrailingSemicolonDoesNotDoubleUp` (`"a=1;"` + jar → exactly `"a=1; j=1"`),
  `::anEmptyCallerHeaderIsDropped`, `::anEmptyOrDelimiterOnlyFieldBetweenOthersLeavesNoGap`: exact formatting of
  degenerate caller headers; other correct merges (e.g. keeping the caller's text as written) differ.

## Grading (`hidden/grade.sh`, `hidden/evaluate.py`)

1. `git checkout <base> -- client/src/test pom.xml client/pom.xml .mvn`, `git clean -fdx` there; delete
   `client/target/surefire-reports` and `client/target/test-classes` (no stale classes).
2. Remove the base's `PrincipalScopedPartitionKeyTest` and `ConnectionOrientedAuthHttp2Test` (internal; the
   reference fix itself breaks their compilation, as any refactoring of that helper would). Their tests are
   not in `base_pass.txt`.
3. Copy `tests1/` and `tests2/`. `test-compile`; if a test file does not compile, it is left out and the
   compile retried (up to 4 times): a hidden file left out counts as failed (e.g. tests2 without the new
   setter), a base test file left out shows up as regressions. On the base this leaves out exactly the two
   tests2 files.
4. One offline `mvn -o test` (`-Dno.docker.tests=true`, failures ignored), then `evaluate.py` on
   `client/target/surefire-reports`: hidden = 36 ids; regression = any `base_pass.txt` test not passing after
   one rerun of the affected classes.

`base_pass.txt`: tests that passed in all 3 offline base runs. `NettyTest::ioUringIsAvailableOnLinux` fails in
Docker (no io_uring) on the base and with the fix, so it is not in the list. Docker/Testcontainers tests are
skipped by `-Dno.docker.tests=true`. No flaky test seen across 3 base runs and the reference runs.

Runtime: ≈ 6 min per grade (suite 1743 tests, incl. compilation) with the host lightly used (task-check: 19 min
for three grades + build check); up to ≈ 14 min when three suite runs share the host. `gradeTimeoutMin` 45.

## publicTest

`cd /work && mvn -o -B -Dno.docker.tests=true -Dtest='org/asynchttpclient/cookie/**,org/asynchttpclient/netty/request/**,org/asynchttpclient/netty/handler/**,org/asynchttpclient/ws/**,org/asynchttpclient/spnego/**' test`
(the existing tests around the changed code; exit 0 in 66 s on the base). It does not detect the bugs.

## Leak scan (`hidden/leakcheck.sh`)

Greps text files of the image for identifiers only the fix or its tests contain (`proxyHopIsPerConnection`,
`anyHopAuthenticatesTheConnection`, `WebSocketMaxDecompressedFrameSize`, `appendKeyPart`, `shadowsSecureCookie`,
`isLoopbackHost`, `withHeaderCookies`, `cookiesReconciled`, the hidden test class names, advisory ids); any
`async-http-client*.jar` or `org/asynchttpclient` directory outside `/work`; `/work/pom.xml` still
3.0.14-SNAPSHOT. Clean.

## Residual hints

- The base already contains the earlier fixes these advisories extend (`PrincipalScopedPartitionKey`,
  `CallerCookies`), which point at the areas involved; that is the code base itself.

## task-check

```
task-check AH04  2026-12-08T17:55:07Z
ok    LF line endings
ok    image builds (mutu-bench/task-ah04)
image size: 1.05 GB
note: ignored, untracked paths in /work (make sure none is tracked upstream): client/target/ 
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":36,"regression":false,"detail":"hidden 0/36 passed; regressions 0/1694"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":36,"total":36,"regression":false,"detail":"hidden 36/36 passed; regressions 0/1694"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":36,"total":36,"regression":false,"detail":"hidden 36/36 passed; regressions 0/1694"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 66 s
TASK-CHECK PASSED
```

Flakiness check: the reference graded 3 more times with `harness/grade-patch.sh AH04 tasks/AH04/reference.patch`,
each `{"solved":true,"passed":36,"total":36,"regression":false,"detail":"hidden 36/36 passed; regressions 0/1694"}`
(336-354 s per grade).

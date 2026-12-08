# A7 validation: proxy-addr GHSA-jqcg-44mw-7w3h

Validated 2026-12-08. `bash harness/task-check.sh A7` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-a7)
image size: 0.80 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":7,"regression":false,"detail":"hidden 0/7, guards 10/10, existing 70/70"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":7,"total":7,"regression":false,"detail":"hidden 7/7, guards 10/10, existing 70/70"}
ok    reference passes (run 1)
ok    reference passes (run 2)
publicTest on base: exit 0 in 1 s
TASK-CHECK PASSED
```

## Source and base

- Advisory: https://github.com/advisories/GHSA-jqcg-44mw-7w3h (published 2026-10-05; affects `>= 1.1.0, < 2.0.8`).
- Fix: jshttp/proxy-addr `780911d8` (2026-09-15), `index.js` + `test/test.js`. Released as 2.0.8 (`a11ad82`).
- Base: `92e103e3` = parent of the fix, `package.json` version 2.0.7. Exported with `git archive` in a
  builder stage, then `git init` + one `base` commit (fixed date). No history, tags or remotes.
- `reference.patch` = `git diff 92e103e3 780911d8 -- index.js` (code only).

## Image

- `FROM mutu-bench/agent`; node 24 from the base image. Size 0.80 GB content (2.99 GB on disk incl. the
  shared base). Build ≈ 25 s.
- The repo has no lockfile (`package-lock.json` is in its `.gitignore`), so `build/package-lock.json` was
  generated once with `npm install --before=2026-09-14` from the base `package.json` and is installed
  with `npm ci` (430 packages, all versions pinned, none newer than the fix; `ipaddr.js` 1.9.1,
  `forwarded` 0.2.0, `mocha` 8.4.0). The lockfile and `node_modules/` are git-ignored, so the workspace
  is clean. npm cache is cleaned.
- No package in the tree (nor in the base image's global CLIs) contains `proxy-addr`.

## Prompt (`prompt.md`)

The advisory text (title, Impact, Patches, Workarounds) under a one-line "this advisory was reported
for the repository in /work; fix the vulnerability" framing.

- Redacted: `Upgrade to proxy-addr 2.0.8.` from Patches (only a pointer to the fixed release; it means
  nothing inside the repo and invites looking for a newer package).
- Kept, per candidates.md: the Patches behaviour sentence ("An IPv4 address now matches an IPv6 trust
  subnet only when that subnet is a genuine IPv4-mapped subnet whose prefix covers the mapped marker").
  The hidden tests check exactly this, including that `::ffff:10.0.0.0/8` must *not* be reinterpreted
  as the IPv4 block `10.0.0.0/8` (it then trusts no IPv4 address at all), which the advisory's Impact
  text alone leaves open.
- Kept: Workarounds (configuration advice, no code).
- No code or diff from the fix.

## Hidden tests and grading

Upstream added one `describe` block with 18 `it` cases. They are split by their result on the base:

| file (in `hidden/test/`) | cases | role |
|---|---|---|
| `ghsa-jqcg-44mw-7w3h.js` | 7 (all fail on the base) | hidden tests; `passed`/`total` count these |
| `ghsa-jqcg-44mw-7w3h-guards.js` | 10 (all pass on the base) | over-blocking guards; a failure = `regression` |
| trimmed | 1 | see below |

Trimmed: `should not trust native IPv6 for a short-prefix mapped subnet` (native `::1`, `::abcd` must not
match `::ffff:10.0.0.0/8`; `::fffe:0:0` must not match `::ffff:0.0.0.0/95`). That is an extra policy
about native IPv6 candidates that the advisory does not describe (it is about IPv4 clients), and those
addresses are reserved space an arbitrary client cannot use.

`grade.sh`:
1. `rm -rf test && git checkout <base> -- test` (drops edited and added test files), then copies the two
   hidden files into `test/`.
2. Runs the hidden file, the guards and the base `test/test.js` (70 tests) each in its own process via
   `hidden/run-mocha.js`, which uses the mocha API: a candidate's `.mocharc.*` or `package.json` "mocha"
   config is not loaded (checked: a patch adding a `.mocharc.js` that stubs `assert.strictEqual` grades
   0/7). `--check-leaks` semantics are on.
3. `solved` = 7/7 hidden and guards 10/10 and existing 70/70. Checked by hand: an over-blocking fix
   (IPv4 never matches an IPv6 subnet) grades hidden 4/7, `regression: true`; a patch emptying
   `test/test.js` is reset (0/7, no regression).

Grader runtime: ≈ 2 s per run (whole `grade-patch.sh`, incl. container start).

## publicTest

`cd /work && npm test` (the repo's own script: `mocha --reporter spec --bail --check-leaks test/`,
70 tests). 1 s on the base.

## Leak scan (`hidden/leakcheck.sh`)

- Greps the whole image (except /proc, /sys, /dev, /grade) for distinctive lines of the fix and its
  tests (`subnetrange >= 96 && subnetip.isIPv4MappedAddress()`, the fix's comments, hidden test titles,
  the advisory id).
- Any directory named `proxy-addr` anywhere (e.g. pulled in by express), npm cache entries for it, and
  `/work/package.json` still at 2.0.7.
- Verified it fires: planting the fixed `index.js` in `/home/agent` and a `node_modules/proxy-addr` dir
  both produce `LEAK` lines. Clean image: `leakcheck A7: clean`, ≈ 2 s.

## Residual hints an arm could find

- `README.md` (base) says IPv4-mapped IPv6 addresses and plain IPv4 are interchangeable ("you do not
  have to specify both `::ffff:a00:1` and `10.0.0.1`"). This is the module's documented contract, not
  a leak, and it supports the mapped-candidate cases below.
- `HISTORY.md` ends at 2.0.7 (2021); nothing about the fix. No CHANGELOG/unreleased entry.
- The fix postdates both models' knowledge cutoff (2026-06).

## Doubts

- 3 of the 7 hidden tests (`::/1` with `::ffff:8.8.8.8`, the mapped-candidate case, and the
  X-Forwarded-For case with socket peer `::ffff:8.8.8.8`) require treating an IPv4-mapped *candidate*
  address like the IPv4 address it carries. The advisory says "an IPv4 address" and names Express
  `req.ip`; on Node's default dual-stack listener IPv4 clients appear exactly as `::ffff:a.b.c.d`, so a
  fix that only handles the dotted-quad form leaves the advisory's attack working for most Express
  apps. I judged this fair without adding a sentence; if you want it explicit, add to the prompt:
  "IPv4 clients may also appear as IPv4-mapped IPv6 addresses (`::ffff:203.0.113.9`)."
- No flaky behaviour seen (task-check twice + 4 extra reference runs, identical).
- Prompt: added (by the coordinator, 2026-12-08) the neutral scope sentence "IPv4 clients may also appear as IPv4-mapped IPv6 addresses (for example `::ffff:203.0.113.9`)." so the 3 hidden tests that depend on it are fair.

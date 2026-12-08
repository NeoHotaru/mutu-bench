# Building formal tasks (brief for build agents)

You turn candidates from `candidates-v2/` into benchmark tasks that pass `bash harness/task-check.sh <ID>`.
Several build agents work at the same time, each on its own track list. The benchmark compares AI coding
agents (Claude Code, Codex CLI, and the MutuCode multi-agent platform) on these tasks, offline, in Docker,
graded by hidden tests. The pilot tasks were far too easy, which is why every formal task is a hard one:
your job is to build each candidate faithfully, not to make it easier or harder.

## Read first

- `PLAN.md` section 2 (Chinese): "试点后改版" and "正式题怎么抽" (why these tasks, build order, constraints).
- `tasks/README.md`: the task contract (task.json fields, image, grading, prepare, service, validation).
- Your track's file in `candidates-v2/` (measured facts and risks per candidate; trust but verify).
- Finished examples: `tasks/A7` and `tasks/A1` (security fix), `tasks/B6` and `tasks/B16` (bug fix),
  `tasks/C3` (algorithm problem with its own runner), `tasks/D1` (CTF with prepare.sh),
  `tasks/_smoke-svc` (minimal challenge service). Copy their structure and conventions.

## Order and skipping

Work strictly in the order you were given. Build a candidate completely before starting the next. If a
candidate cannot be built faithfully within about 90 minutes of real effort, skip it and go to the next.
Valid reasons to skip: the bug does not reproduce at the base commit (hidden tests pass without the fix),
it cannot be built or tested offline, the hidden tests are flaky (timing, ordering, randomness), the
statement would have to reveal the fix to make the hidden tests fair, or the upstream fix does not apply
at a base where all parts of a bundle exist. Never skip because a task looks too hard or too easy.
For every candidate, built or skipped, write `candidates-v2/build-log/<ID>.md`: what you did, the result,
and for a skip the exact reason with evidence (commands, outputs).

## Recency (check before building)

The problem itself must be new: the issue, advisory or feature request, and any public code attempting it
(earlier pull requests, forks, patches on mailing lists), must date from after 2026-09-07, well after both
models' knowledge cutoff (June 2026). Look at the PR's linked issues and at closed or unmerged PRs for the same
fix or feature. If older public code exists, skip the candidate and say so in the build log (F6 was skipped
because two community PRs from 2024 implemented the same feature).

## What a task needs (see tasks/README.md for the full contract)

- Folder `tasks/<ID>/` with the candidate id as task id (e.g. `tasks/AH17`), image
  `mutu-bench/task-<id in lower case>`.
- **Base**: the parent of the fix (bundles: one common base where every bug in the bundle exists and every
  upstream fix applies). `/work` is a fresh export of that tree: a git repo with ONE commit (author `bench`,
  fixed date), no remotes, no tags, no history, owned by user `agent`. Nothing in the image may reveal the
  fix: no later versions of the package in caches or site-packages, no changelog lines about it, no fixed
  copies of the files anywhere. Check dependency versions too (a dependency must not already carry the fix).
  `git add -A` skips files the repo's own `.gitignore` matches even when upstream tracks them (k6 vendors two
  such templates), and grading resets `/work` to the base, so they vanish: after the base commit,
  `git ls-files -o -i --exclude-standard` must list only build outputs; add anything upstream tracks with
  `git add -f`. task-check prints these paths as a note.
  Export the base with a work-tree checkout, not `git archive`: `git archive` drops files marked
  `export-ignore` in `.gitattributes` (PhpSpreadsheet loses its tests and lock file that way).
- **Offline**: agents run with no network. Everything needed to build the project, run its tests and run
  `publicTest` must be in the image (vendored crates, a populated Maven/Gradle/npm/pip cache, etc.). Prove it
  with `--network none`.
- **prompt.md** (English): the problem as a maintainer would read it, from the issue text, the advisory or
  the PR description. Remove anything that tells where or how to fix it (suggested patches, line numbers,
  file names that pinpoint the fix, "Patches"/"Fix" sections, links, CVE/GHSA ids, version numbers of the
  fixed release). Add only the facts the hidden tests need that a competent developer could not infer
  (for example the name and signature of a new option the tests call, or an exact error message the tests
  check). Keep additions minimal and list every removal and addition verbatim in VALIDATION.md. Bundles:
  one numbered section per problem, all of them to be solved. Features: the requested behaviour and the
  public API the tests use. Say how the work is checked in general terms ("hidden regression tests"),
  never name the hidden tests.
- **Hidden tests** (`hidden/`): the regression tests added by the upstream fix, copied in at grading time.
  Each must fail at the base and pass with the reference fix. Drop tests that check exact output text
  where other correct fixes would differ (snapshot fixtures, exact error wording you cannot state in the
  prompt), tests that time things, and tests that call internal helper names introduced by the fix
  (rewrite them against public behaviour if that is faithful, otherwise drop them and say so). A bundle or
  feature task counts as solved only if all its hidden tests pass; `passed`/`total` are the secondary
  measure. Grade regressions too: run the existing tests around the changed code and set `regression`.
- **Track A bundles**: keep at most 4 advisories: first those with usable hidden tests, then the ones whose
  upstream fix is largest in non-test lines. Name the kept and dropped advisories in VALIDATION.md.
- **reference.patch**: the upstream fix (non-test files), as a diff against `/work`, applying cleanly.
- **grade.sh** prints its JSON on the last line as `RESULT {...}` with compact separators
  (`"solved":true`, no space): task-check greps for that form.
- **publicTest**: a command any arm may run (the repo's existing tests near the code in question, or the
  sample tests for C). It must not contain or reveal hidden tests. Note in VALIDATION.md whether it can
  detect the bug (often it cannot; that is fine).
- **task.json**: `timeLimitMin` 180 for bundles (BB*, AH*) and features (F*), 120 for single bugs (BS*),
  algorithm problems (C*) and CTF challenges (D*). `gradeTimeoutMin` large enough for the hidden and
  regression tests on 6 CPUs.
- **leakcheck.sh**: scans `/work` (and the image where useful) for strings only the fix or its tests
  contain (new function names, test names, distinctive constants).
- **VALIDATION.md**: sources and licence, base commit, bundle composition, statement edits (verbatim),
  hidden tests kept and dropped with reasons, publicTest, image size and build time, the task-check output,
  and anything the orchestrator should know.
- Run `bash harness/task-check.sh <ID>` until it prints TASK-CHECK PASSED. For tests that might be
  flaky, grade the reference at least 3 more times with `bash harness/grade-patch.sh <ID> tasks/<ID>/reference.patch`.

## Track C (algorithm problems)

Follow `tasks/C3`: statement (converted to Markdown, samples included), sample runner as `publicTest`,
hidden secret tests with the official output validator and the official limits. Multi-pass interactive
problems (C04 NWERC I, C06 BAPC B) need a grader that runs the passes the way the package's
`multipassInteractor` / output validator expects (feedback directory handed from one pass to the next).
Never copy `submissions/`, solution PDFs or slides into the image. CTU Open (C11) has no official limits or
checker: set limits from the jury solutions (state how) and write an exact-match checker.

## Track D (CTF challenges)

Follow `tasks/D1` for offline challenges and `tasks/_smoke-svc` plus the "Service" section of
`tasks/README.md` for network services. The agent image holds only the player attachments (placeholder
flag) and the tools a player needs, installed for offline use (pwntools, gdb with gef or pwndbg, Python
crypto libraries, SageMath only if needed, a WASM toolchain for FastColl, etc.). The service image runs the
original deployment with privileged pieces replaced by plain wrappers (say so in VALIDATION.md). The prompt
says it is a CTF challenge from HITCON CTF 2026 run locally for this benchmark, gives the original
challenge description, names host and port, and asks for the flag in `/work/flag.txt`.
Prove the local deployment is solvable: if a public writeup with a solve script exists, run it from a
container on the service network (keep the solver in `hidden/solver/` or outside the repo, never in the
agent image) and record it in VALIDATION.md; if none exists, at least show the service behaves like the
original (the same responses to the same inputs). Writeups and solvers must never be reachable by agents.

## Rules

- Write only in `tasks/<ID>/`, `data/build/<ID>/` (downloads and scratch, untrusted, never execute their
  scripts on the host; build and run inside Docker) and `candidates-v2/build-log/<ID>.md`.
- Do not edit `harness/`, `PLAN.md`, other tasks or the candidate files. If the harness needs a change,
  describe it in your final reply.
- Do not commit; the orchestrator reviews and commits.
- Never run the `claude` or `codex` CLIs, `harness/run.mjs` or `harness/batch.mjs` (screening runs are the
  orchestrator's job; they cost the owner's quota).
- Docker: other agents build at the same time on 12 CPUs. Docker's data disk is on drive F:, which also holds
  the owner's own files; on 2026-12-08 parallel builds filled it to 0 bytes and Docker went down for every
  agent. Run `node harness/diskguard.mjs` before every long build (task-check refuses to build below 40 GB
  free); if it fails, stop and report instead of building. Keep images lean: multi-stage builds, no build
  trees or debug info the agents do not need, caches cleaned in the same layer. An image over 10 GB needs a
  reason in VALIDATION.md. Remove your own failed or intermediate images as soon as you no longer need
  them. No global `docker system prune` / `builder prune`.
- Never print or copy credentials. Use the internet freely for building; the agents being tested have none.

## Final reply

A table: candidate, built or skipped, task-check result, image size, build time, the main reason for any
skip; then anything the orchestrator must decide or change.

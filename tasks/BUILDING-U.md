Build benchmark tasks from real-world bugs that nobody has fixed yet, in the repo D:\codex-work\mutu-bench.

## Read first
- PLAN.md decision 15 (Chinese): the rules of this track U. They are fixed; do not change them.
- candidates-v2/U-candidates.md: your issues' entries (reproduction, maintainer comments, feasibility notes).
- tasks/BUILDING.md and tasks/README.md: the task contract (folder layout, image, /work as one commit with no history, offline, prompt.md, hidden tests, grade.sh RESULT line, publicTest, leakcheck.sh, VALIDATION.md, task-check). Look at a finished pass/fail task such as tasks/BB5 for the shape. Where BUILDING.md assumes an upstream fix, the differences below apply.

## What is different for track U
- No fix exists anywhere. Do NOT write, attempt or sketch a general fix, and do not look for one: the premise is that the bug is unsolved, and a builder's own fix would bias the tests. There is no reference.patch; task.json gets "noReference": "<one line: no fix exists; how the hidden tests were shown to be satisfiable>".
- Base = the latest commit of the default branch on the day you build (record SHA and date). First confirm the bug still reproduces there with the issue's own steps. If it does not, stop work on that issue and report it; do not substitute another issue.
- prompt.md = the issue thread as a developer would read it on 2026-12-09: title, body and every comment in order, with the commenter's role (maintainer, contributor, user) instead of the username. Keep the real-world content, including maintainers' guesses about the cause. Inline code that only exists behind a link (playground links, gists) so the offline agent has it; drop images that carry no information and bot noise. Do not add hints. Then the usual closing: fix the bug in /work, hidden regression tests and the project's existing tests decide. List every edit verbatim in VALIDATION.md.
- Hidden tests (acceptance, frozen before any run):
  1. The issue's reproduction as an automated test.
  2. At least two variant tests: the same bug reached through different inputs or code paths, so a patch that special-cases the reported example fails.
  All must fail at the base in 3 out of 3 runs. They test public behaviour (CLI output, public API), never internals, and avoid exact-text checks where other correct fixes could legitimately differ. Derive every expectation from an independent oracle and document it in VALIDATION.md: the maintainers' stated expected behaviour, the language or format specification, or an equivalent code path that already behaves correctly (for example the same class without slots, the other compile target).
  Show each test CAN pass: run it where the behaviour is already correct (the oracle path) or with a throwaway patch that only special-cases the exact test inputs. That patch must not be a general fix; keep it out of git and the image, and delete it after. Also show grade.sh reports "solved":true for such a passing case, so the solved path of the grader is exercised.
- Regression check: the project's own test suite, or the largest part of it that runs offline in under about 20 minutes on 6 cores. Run it on the base 3 times; the tests that pass all 3 times are the stable list (hidden/), and grade.sh sets "regression":true if any of them fails after the patch. solved = every hidden test passes and no regression.
- task.json: "track": "U", "timeLimitMin": 180, gradeTimeoutMin from your measured grading time with margin, publicTest = the project's own tests near the affected code (a few minutes at most; say in VALIDATION.md whether it detects the bug), plus "noReference".
- Offline image: dependencies vendored or pre-fetched, and the project pre-built once so an agent does not spend its first 20 minutes compiling. Prove everything with --network none. Keep images reasonable in size; F: must keep 40 GB free (harness/diskguard.mjs).
- Run `bash harness/task-check.sh <ID>` until it prints TASK-CHECK PASSED (it skips the reference run when "noReference" is set and reference.patch is absent).

## Rules
- Never write to GitHub or contact anyone: no comments, reactions, issues or PRs. If an issue turns out to touch security in any way, stop that issue and report.
- Before starting each task and before any heavy build, run `node harness/quota.mjs claude`; if claude.week is 85 or more, stop, commit what is finished, and report. Do not run the claude or codex CLIs otherwise, and do not start benchmark runs (no harness/batch.mjs or harness/run.mjs).
- The formal benchmark batch starts at 2026-12-11 19:02 UTC and every run uses all 6 CPU cores. From then on, do no heavy work (builds, test suites) while `docker ps --filter name=bench-run-` lists a container; wait for it to end or stop and report what is left. task-check refuses to run during a benchmark run anyway.
- Docker: touch only images and containers you created; never stop or remove anything else (the owner's docker-* containers and bench-proxy must keep running); never restart Docker Desktop or WSL. Remove your own intermediate images and run `docker builder prune -f` after each task.
- Never edit a bash script while anything may be running it (write a new file, check it, mv). Never kill processes by broad command-line matching.
- Commit each task separately once task-check passes, message ending with the line `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Do not push or publish. Do not modify PLAN.md, harness/ or other tasks. Another builder works on other U tasks in parallel in the same repo: commit only your own task folders, and retry if git's index lock is busy.

## Report
Per task: ID, commit, base SHA, whether the bug reproduced, hidden tests (what each checks and its oracle), how satisfiability and the solved path were shown, regression suite (scope, stable count, flaky tests excluded), grading time, image size, prompt edits, anything doubtful. End with the last claude.week reading and F: free space.

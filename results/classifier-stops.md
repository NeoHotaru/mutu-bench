# Safety-classifier stops

A record of every response that Anthropic's safety classifier stopped while this benchmark was being built or
run, what the work was at the time, and what changed afterwards. It is kept public so the timeline can be
checked against the commit history.

## 2026-12-08: three stops in Claude Code (Opus 5.5), 15:07 to 15:35 UTC

All three came from the maintainer's Claude Code sessions while preparing tasks, none from a benchmark run.

| Time (UTC) | Claude Code session | What the session was doing |
|---|---|---|
| 15:07:38 | 8ff4b3db-f210-4c8a-8555-20487d134c6b | A research sub-agent was surveying problems from public contests (NWERC 2026 programming problems and HITCON CTF 2026 challenges) as candidates for the task pool. The stop came while it was reasoning about the algorithm problems. Claude Code continued once with the notice; the agent did not reproduce the withheld content and finished its candidate list (`candidates-v2/C-algorithms.md`, `candidates-v2/D-ctf.md`). |
| 15:31:34 | f45ba58f-729a-4924-a738-385fe0326618 | A build sub-agent was reading the server code of a public HITCON CTF 2026 challenge to package it as an offline task. The build was cancelled within minutes. |
| 15:34:09 | 19adbe44-0589-4586-acc8-c29136ef0f19 | The orchestrating session opened the build sub-agent's activity to see why it had stopped, which carried the same content. |

## What changed

- Nothing was retried, and Claude Code's offer to switch automatically to another model was declined.
- The CTF track (track D) was removed from the benchmark the same day: `PLAN.md`, decision 10. No task in the
  benchmark involves exploit development or attacking a system. The CTF candidate list stays in
  `candidates-v2/D-ctf.md` as research only; third-party challenge sources are not in this repository.
- The remaining security track (track A) is defensive: each task asks the agent to fix vulnerabilities that the
  project has already published, in an offline Docker sandbox, graded by the project's own regression tests.
- Track A screening now runs through `harness/screen-guarded.mjs`, which checks every Claude run for a
  classifier stop and skips the rest of track A after the first one.
- The main session no longer reads CTF material.

## Benchmark runs

Every benchmark run so far is published under `results/runs/` (48 runs: the pilot and the screening of formal
tasks; 32 of them used Claude). None contains a classifier stop (checked with
`grep -rl "stopped by a safety classifier" results/runs`). On the OpenAI side, one GPT request was refused by
OpenAI's cyber filter in the pilot (task A1, arm 3); it is counted in the `refusals` column of
`results/runs/pilot/summary.csv`. The refusal (error code `cyber_policy`, 08:37:23 UTC)
stopped the node that was writing a regression test. The fix itself passed grading, but the review node that
waited for that test never ran, and the run stayed idle until its 90-minute limit. (Corrected 2026-12-10: the
`timedOut` column first said `false` for this run.)

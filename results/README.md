# Results

Raw records of the benchmark runs, published as they come in. The analysis comes later in the report; these
folders exist so every number can be checked against what the agents actually did.

- `runs/pilot/`: the six-task pilot (all five arms per task). `pilot-superseded/` holds two pilot runs that were
  re-run on a newer MutuCode build, kept for completeness.
- `runs/screen/`: screening of the formal tasks (arms 1 and 2 once each, 30-minute cap; a task is dropped when
  both solve it within 20 minutes). `screen-verdicts.json` has the verdicts: 13 of 15 were dropped, and the
  code track stopped there (PLAN decision 13).
- `runs/r-probe/`: the first research-track run (AtCoder Heuristic Contest 072, one Claude Code session, 4 hours,
  told to keep improving until the time runs out). `grade/curve.json` has the score every 30 minutes on 200 of the
  2000 test cases and the final score on all of them, as a rank among the human contestants.
- `<batch>/results.json`, `summary.csv`: one row per run (outcome, time to solve, cost, tokens, refusals, audit).
- `classifier-stops.md`: every response a safety classifier stopped while the benchmark was built or run.

## One run folder

| File | Content |
|---|---|
| `meta.json` | task, arm, models, CLI versions, image digest, resource limits, timing, snapshot sizes |
| `harness.log` | the runner's log |
| `bench/` | the exact prompt and start command the agent got (credentials are mounted as files and never logged) |
| `agent.jsonl`, `agent.stderr.log` | the agent's full output stream (Claude Code stream-json, Codex JSON events, or the MutuCode driver log) |
| `sessions/` | the model session transcripts from the agent's home folder (Claude Code and Codex), all nodes for MutuCode |
| `snapshots/final.patch` | everything the agent changed in `/work` (a note replaces build output when the patch was huge) |
| `grade/` | hidden-test result (`final.json`, `final.log`) and the solve curve over time (`curve.json`) |
| `proxy.jsonl` | every network request the sandbox made, with the allow/deny decision |
| `audit.json` | the post-run audit (no lookups, no blocked hosts, no access to hidden files) |
| `timelapse.mp4` | MutuCode runs: the canvas recorded during the run |

## What is left out

- Login state: the agent's home archive is not published, only the transcripts extracted from it. Account
  identifiers, credentials, e-mail addresses of the operator and host paths are replaced by `<redacted>` or
  `<home>` (`harness/export-runs.mjs`, which also fails on anything that still looks like one).
- CTF runs of the pilot (task D1): only metadata and grades, because their transcripts and patches quote
  third-party challenge sources that may not be redistributed.
- Research runs (tasks R*): no prompt, transcripts or per-test log, because they quote or derive from AtCoder's
  problem statement, tools and inputs, which AtCoder's terms do not let us share. The agent's code
  (`final.patch`), the grades and the score curve are published.
- Unfinished runs (no final grade yet).

Regenerate with `node harness/export-runs.mjs`.

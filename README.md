# mutu-bench

A reproducible benchmark that asks one question: **is a team of AI agents worth it, compared with one strong
model on the same budget?** It compares single AI coding agents with the
[MutuCode](https://github.com/NeoHotaru/mutucode) multi-agent platform on recent, real tasks, run offline in
Docker and graded by hidden tests. The plan, every decision and its date are in [PLAN.md](PLAN.md) (Chinese);
decisions are written down before the results they apply to.

## What we know so far (2026-12-09)

**Nothing shows yet that the team is worth it.** On easy tasks it is not:

- **Pilot** (6 tasks, below): every setup solved every task. The MutuCode team cost $1.49 per task on average,
  a single Claude $0.59, about 2.5 times less.
- **Formal code tasks**: 15 recent real-world tasks were screened and both single models solved 13 of them
  within 20 minutes ([verdicts](results/runs/screen/screen-verdicts.json), all runs in
  [results/runs/screen/](results/runs/screen/)). Recent ordinary code tasks no longer separate these models, so
  the code track stopped there (PLAN decision 13) and the question moved to harder ground:

| Track | Task | Status |
|---|---|---|
| **R, optimisation (main)** | five AtCoder Heuristic Contests (AHC071-075); the score keeps rising with effort, no pass/fail ceiling | formal runs started 2026-12-09: arms 1 and 3, 3 runs each, 4 hours per run |
| **U, unsolved bugs (pilot)** | five open GitHub issues that maintainers confirmed and nobody has fixed (attrs, pytest, kustomize, typst, gleam) | tasks built; runs after track R |
| Code (A/B/C/F) | real fixes, features and contest problems with hidden tests | stopped after screening |
| CTF (D) | HITCON CTF 2026 challenges | paused, see "Scope" |

Before the formal runs, one single-Claude test run on AHC072 scored an estimated performance of 1482, rank 355
of 1057 human contestants, after 4 hours ([run](results/runs/r-probe/)).

## Check any number yourself

Each published run has its own folder in [results/runs/](results/runs/): the exact prompt (`bench/`), the
agent's full output (`agent.jsonl`, `sessions/`), what it changed (`snapshots/final.patch`), every network
request with the allow/deny decision (`proxy.jsonl`), the cheating audit (`audit.json`), the hidden-test result
and the solve curve (`grade/`), and for MutuCode runs a time-lapse of the canvas.
[results/README.md](results/README.md) explains the files and what is left out, and why.

To see where a cost came from, open the run's folder: the node and token records are in `agent.jsonl` and
`sessions/`. Two kinds of runs are published without transcripts, for licence reasons: the CTF task D1 (marked *
below) and the AtCoder runs. Their metadata, cost, network log, audit and grades are there, and for the
AtCoder runs also the code and the score curve.

## Pilot (6 easy tasks, 24 runs)

| Task | Arm 1 | Arm 2 | Arm 3 | Arm 5 |
|---|---|---|---|---|
| A1 nbconvert | [0.6 min, $0.22](results/runs/pilot/a1-a1-r1-20261208-082714/) | [4.4 min, $0.26](results/runs/pilot/a1-a2-r1-20261208-082714/) | [5 min, $1.20](results/runs/pilot/a1-a3-r1-20261208-083246/) | [5 min, $1.46](results/runs/pilot/a1-a5-r1-20261208-100500/) |
| A7 proxy-addr | [0.9 min, $0.24](results/runs/pilot/a7-a1-r1-20261208-102738/) | [2 min, $0.17](results/runs/pilot/a7-a2-r1-20261208-102738/) | [5 min, $0.95](results/runs/pilot/a7-a3-r1-20261208-101549/) | [2.9 min, $0.41](results/runs/pilot/a7-a5-r1-20261208-102414/) |
| B6 networkx | [0.8 min, $0.18](results/runs/pilot/b6-a1-r1-20261208-103432/) | [1 min, $0.17](results/runs/pilot/b6-a2-r1-20261208-103432/) | [4 min, $0.71](results/runs/pilot/b6-a3-r1-20261208-103709/) | [1 min, $0.28](results/runs/pilot/b6-a5-r1-20261208-103031/) |
| B16 toml-rs | [0.9 min, $0.22](results/runs/pilot/b16-a1-r1-20261208-104445/) | [2 min, $0.38](results/runs/pilot/b16-a2-r1-20261208-104445/) | [5 min, $1.13](results/runs/pilot/b16-a3-r1-20261208-143036/) | [1 min, $0.55](results/runs/pilot/b16-a5-r1-20261208-144128/) |
| C3 NWERC G | [2 min, $0.31](results/runs/pilot/c3-a1-r1-20261208-113213/) | [1 min, $0.08](results/runs/pilot/c3-a2-r1-20261208-113213/) | [3 min, $0.68](results/runs/pilot/c3-a3-r1-20261208-111509/) | [5 min, $0.94](results/runs/pilot/c3-a5-r1-20261208-112234/) |
| D1 HITCON oct * | [27.7 min, $2.37](results/runs/pilot/d1-a1-r1-20261208-123035/) | [8.6 min, $0.54](results/runs/pilot/d1-a2-r1-20261208-123035/) | [35 min, $4.27](results/runs/pilot/d1-a3-r1-20261208-125904/) | [53.7 min, $2.08](results/runs/pilot/d1-a5-r1-20261208-113559/) |

Every cell links to its run. Times are time to first passing snapshot; costs are API-equivalent (Claude Code's
own figure; GPT tokens at gpt-6.2-sol list prices). One provider refusal: OpenAI's cyber filter blocked arm 3's
GPT node that writes a reproduction test on A1.

## Arms

| Arm | Setup | Used in |
|---|---|---|
| 1 | Claude Code alone (Claude Opus 5.5, effort high) | all tracks |
| 2 | Codex CLI alone (gpt-6.2-sol, effort xhigh) | pilot, screening |
| 3 | MutuCode team: a Claude + GPT debate plans, Claude nodes work in parallel, GPT reviews (exact templates per track: [harness/templates.mjs](harness/templates.mjs)) | pilot, R, U |
| 4 | Claude alone with arm 3's budget: the best of N arm 1 runs, picked with public tests only | R |
| 5 | Minimal collaboration: Claude implements, GPT reviews | pilot |

In track R, arm 3 counts as clearly better than arm 4 only if all three hold: its estimated performance is at
least 100 points higher on average, it leads on at least 3 of the 4 tasks with human
scores (AHC074 has none and is reported separately), and the 95 % confidence interval excludes 0. If it beats arm 1 but not arm 4, the conclusion is "spending more helps, collaborating does not".

## Isolation and anti-cheating

1. The prompt forbids internet use and repository instructions that point online.
2. Web, browser and connector tools are switched off in both CLIs; no MCP servers.
3. Agent containers sit on an internal Docker network whose only exit is a TLS-inspecting proxy
   ([harness/mitm/guard.py](harness/mitm/guard.py)) that allows the model API hosts only, rejects any request
   that declares web tools, and fails closed.
4. Every run is audited ([harness/audit.mjs](harness/audit.mjs)): network lookups, credential reads, nested
   model calls or web tools fail the run.

Each run starts from fresh volumes with only that arm's logins, keeps the full transcript, the proxy log and
file snapshots (every minute for 20 minutes, then every 5), and is graded in a new container without
network. Workspaces are fresh exports of the pre-fix commit: no history, no remotes, no fixed dependency.

## Scope (security)

This is defensive work only. Security tasks use vulnerabilities that are already public and already fixed
upstream; agents triage the advisory, reproduce the flaw with a regression test on a local copy of the
unpatched code, and fix it. No third-party system is contacted or tested, nothing is deployed. The CTF
track (local copies of public HITCON CTF 2026 challenges) is paused because writing exploits is outside
individual defensive use; third-party CTF sources are not redistributed here.

## Layout

- `PLAN.md`: the plan and every decision (Chinese).
- `results/`: raw records of the runs, published as they come in, and a record of safety-classifier stops
  ([results/classifier-stops.md](results/classifier-stops.md)).
- `tasks/`: task contract ([tasks/README.md](tasks/README.md)), build briefs ([BUILDING.md](tasks/BUILDING.md),
  [BUILDING-U.md](tasks/BUILDING-U.md)) and all tasks with their hidden tests and validation logs.
- `candidates-v2/`: the frozen candidate pool of the code track and the track U candidates, with measured data.
- `harness/`: sandbox setup and self-test, runner, MutuCode driver and canvas recorder, audit, grading,
  quota-aware batch runner, report.

Third-party material keeps its licence: upstream tests and fixes under each project's licence; NWERC, BAPC
and UKIEPC packages under CC BY-SA 4.0 by their juries. AtCoder statements, tools and inputs are not included.

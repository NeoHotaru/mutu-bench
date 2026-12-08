# mutu-bench

A reproducible benchmark that asks one question: **does a multi-agent workflow write better code than a
single strong model, once both get the same budget?** It compares single AI coding agents with the
[MutuCode](https://github.com/NeoHotaru/mutucode) multi-agent platform on hard, recent, real tasks, run
offline in Docker and graded by hidden tests.

Status (2026-12-08): harness finished and tested, 6-task pilot done, formal tasks being built. The full plan,
in Chinese, is [PLAN.md](PLAN.md); this page summarises it.

## Arms

| Arm | Setup |
|---|---|
| 1 | Claude Code alone (Claude Opus 5.5, effort high) |
| 2 | Codex CLI alone (gpt-6.2-sol, effort xhigh) |
| 3 | MutuCode workflow: a Claude + GPT debate lead, then implement (Claude) and reproduce (GPT), then review (GPT) |
| 4 | Claude Code alone, run N times with the same total budget as arm 3; one result picked with public tests only |
| 5 | Minimal collaboration: Claude implements, GPT reviews |

Collaboration counts as worth it only if arm 3 solves significantly more tasks than arm 4 (p < 0.05) and at
least 3 more of 26.

## Tasks

All tasks were made public after 2026-09-07, months after both models' knowledge cutoff (June 2026).

| Track | Source | Graded by |
|---|---|---|
| A security fixes | GitHub Security Advisories with upstream fixes and regression tests, bundled 2 to 4 per task | maintainers' regression tests, no regressions |
| B bug fixes | issues fixed in well-known projects; single issues and bundles of 2 to 3 | maintainers' regression tests, no regressions |
| F features | merged feature PRs, 200 to 1500 lines, implemented from the PR description | the PR's own tests |
| C algorithms | contest problems solved by under 10 % of teams (NWERC, BAPC, UKIEPC, CTU Open 2026) | official tests, limits and validators |

Formal set: 26 tasks (A 7, B 7, F 6, C 6) with three objective difficulty levels per track. The candidate
pool ([candidates-v2/](candidates-v2/)) was frozen before any task was built or screened; a seeded shuffle
([harness/draw.mjs](harness/draw.mjs)) fixes the build order. Candidates that both solo arms solve within
20 minutes are dropped as too easy. A track of CTF challenges (HITCON CTF 2026) is paused: see "Scope".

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

## Pilot (6 easy tasks, 24 runs)

Every arm solved every task, which is why the formal set was rebuilt around hard tasks.

| Task | Arm 1 | Arm 2 | Arm 3 | Arm 5 |
|---|---|---|---|---|
| A1 nbconvert | 0.6 min, $0.22 | 4.4 min, $0.26 | 5 min, $1.20 | 5 min, $1.46 |
| A7 proxy-addr | 0.9 min, $0.24 | 2 min, $0.17 | 5 min, $0.95 | 2.9 min, $0.41 |
| B6 networkx | 0.8 min, $0.18 | 1 min, $0.17 | 4 min, $0.71 | 1 min, $0.28 |
| B16 toml-rs | 0.9 min, $0.22 | 2 min, $0.38 | 5 min, $1.13 | 1 min, $0.55 |
| C3 NWERC G | 2 min, $0.31 | 1 min, $0.08 | 3 min, $0.68 | 5 min, $0.94 |
| D1 HITCON oct | 27.7 min, $2.37 | 8.6 min, $0.54 | 35 min, $4.27 | 53.7 min, $2.08 |

Times are time to first passing snapshot; costs are API-equivalent (Claude Code's own figure; GPT tokens at
gpt-6.2-sol list prices). One provider refusal: OpenAI's cyber filter blocked arm 3's GPT node that writes a
reproduction test on A1.

## Layout

- `PLAN.md`: the plan and every decision (Chinese).
- `harness/`: sandbox setup and self-test, runner, MutuCode driver and canvas recorder, audit, grading,
  quota-aware batch runner, report.
- `tasks/`: task contract ([tasks/README.md](tasks/README.md)), build brief ([tasks/BUILDING.md](tasks/BUILDING.md)),
  the pilot tasks and, as they pass validation, the formal tasks.
- `candidates-v2/`: the frozen candidate pool with measured data, build order and build logs.
- `results/`: raw records of every run so far (transcripts, patches, grades, network logs, audits), published
  as they come in ([results/README.md](results/README.md)), and a record of safety-classifier stops
  ([results/classifier-stops.md](results/classifier-stops.md)).

Third-party material keeps its licence: upstream tests and fixes under each project's licence; NWERC, BAPC
and UKIEPC packages under CC BY-SA 4.0 by their juries.

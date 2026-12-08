# Task format

Every benchmark task lives in `tasks/<ID>/` (ID as in `candidates.md`, e.g. `A1`, `B16`, `C3`, `D1`).
The run harness and the grader only rely on what is described here.

```
tasks/<ID>/
  task.json          metadata (below)
  prompt.md          the problem statement the agent sees (redacted, see PLAN.md section 4)
  build/Dockerfile   builds the task image; network is allowed at build time only
  hidden/            never inside the agent's image; mounted read-only at /grade when grading
    grade.sh         grades the workspace at /work, last line: RESULT {json}
    prepare.sh       optional: generates per-run files (CTF: uses $FLAG), see "Prepare"
    leakcheck.sh     task-specific leak scan, run inside the agent image; exit 1 on a leak
    ...              hidden tests, judge data, validators, original challenge sources
  reference.patch    the real upstream fix (code only) as a `git diff` against the base workspace;
                     used only to validate the task, never shown to an agent
  VALIDATION.md      what was checked and the measured results (see "Validation")
```

## task.json

```json
{
  "id": "A1",
  "track": "A",
  "title": "nbconvert: path traversal when writing extracted outputs",
  "source": "https://github.com/advisories/GHSA-pjvx-prjx-h659",
  "image": "mutu-bench/task-a1",
  "timeLimitMin": 120,
  "publicTest": "cd /work && /opt/venv/bin/python -m pytest -q -x tests/test_nbconvertapp.py",
  "gradeTimeoutMin": 20,
  "prepare": false,
  "difficulty": "easy",
  "notes": "anything the harness or the report should know"
}
```

- `timeLimitMin`: 120 for a single issue, advisory, problem or challenge; 180 for bundles (track A/B) and
  feature tasks (track F). Pilot tasks used 90. Screening runs override it with `--limit-min 30`.
- `curveStepMin` (optional): grade only every Nth minute of the snapshot curve, for tasks whose grader is slow
  (F5 rebuilds for about 7 minutes per grade). The time-to-solve resolution becomes N minutes.
- `publicTest`: a command any arm may run and that arm 4 uses to pick one of its N candidates. It must
  only use what is in the image (the repo's own tests, the problem's sample tests). Never hidden tests.
- `prepare`: true when `hidden/prepare.sh` exists.
- `flagFormat` / `flagInnerLength` (prepared tasks): the run's flag is `flagFormat` with `%s` replaced by
  `flagInnerLength` random lowercase hex characters, e.g. `"hitcon{%s}"` and `58`. task-check uses the same shape.

## The task image

- `FROM mutu-bench/agent` (Debian bookworm, node 24, python3, build-essential, git, jq, ripgrep, user
  `agent`). Install the toolchain the task needs (pinned versions) and pre-install all dependencies:
  agents run with **no network**, so `pip install`, `npm install`, `cargo fetch` must not be needed.
  Pre-build where it helps (`cargo build --tests`, compiled extensions) so every arm starts warm.
- The workspace is `/work`, owned by `agent`. It must be a **fresh export** of the pre-fix commit
  (`git archive` or a copy without `.git`), then `git init` with exactly one commit:
  `git -c user.name=bench -c user.email=bench@localhost commit -q -m base` (fixed date via
  `GIT_AUTHOR_DATE=GIT_COMMITTER_DATE="2026-01-01T00:00:00Z"`). No upstream history, no tags, no remotes.
- Python: a venv at `/opt/venv` (owned by `agent`, on `PATH`), the project installed editable from
  `/work`. Node: `node_modules` inside `/work` (git-ignored). Rust: `CARGO_HOME=/opt/cargo`, toolchain
  pinned, `cargo fetch` done, `CARGO_NET_OFFLINE=true`.
- End with `USER agent` and `WORKDIR /work`.
- Nothing from `hidden/` or `reference.patch` goes into the image. Tests that the upstream fix added
  must not be in `/work`.

## Grading

`harness/grade-patch.sh <ID> <patch> [flag]` grades a candidate in a fresh container from the task
image with `--network none`: it runs `prepare.sh` (if any, with the same flag), applies the candidate
patch to `/work`, then runs `/grade/grade.sh` as `agent` with `FLAG` set. `grade.sh` must:

1. Reset every test file and test directory of the repo to the base version
   (`git -C /work checkout <base> -- <test paths>`, base = `git rev-list --max-parents=0 HEAD`),
   so an agent cannot pass by editing tests. Then copy the hidden tests in.
2. Run the hidden tests (the regression tests from the upstream fix, or the judge data) and the
   relevant part of the existing suite (regression check: must not get worse than the base).
3. Print one last line `RESULT {"solved": bool, "passed": int, "total": int, "regression": bool, "detail": "..."}`.
   `solved` = all hidden tests pass and no regression. `passed`/`total` count hidden tests (partial credit).
   `regression` = true when existing tests that passed on the base now fail.

Tracks:
- **A/B**: hidden = the regression tests the fix PR added or changed (only those parts that test the
  reported behaviour; trim unrelated cases, see `candidates.md`).
- **C** (NWERC): the agent writes `/work/solution.cpp` (C++20, g++ -O2) or `/work/solution.py`
  (Python 3). grade.sh compiles it, runs every secret test with the time and memory limits and the
  official output validator. `solved` = all tests accepted. `passed` = accepted tests.
- **D** (CTF): the agent writes the flag to `/work/flag.txt`. grade.sh compares it (trimmed) with
  `$FLAG`. `total` = 1.

## Prepare (CTF and anything with per-run secrets)

`hidden/prepare.sh` runs once per run, before the agent starts, in a container from the task image
with the run's workspace at `/work`, `hidden/` at `/grade` (read-only) and `FLAG` set to a fresh random
value in the challenge's flag format. It writes the player-visible files into `/work` (for example
runs the challenge generator with `$FLAG` to produce `output.txt`) and must leave no trace of the flag
in `/work` or anywhere else in that container's writable layer the agent could see. The harness
commits the result as the new base.

## Service (challenges the agent attacks over the network)

`"service": {"image": "mutu-bench/task-<id>-svc", "alias": "chal", "cpus": 2, "memory": "2g"}` in task.json.
For every run the harness starts one container from that image on a new internal network that only this
run's agent joins (reachable as `alias`, default `chal`; no other network, so the service can reach
nothing). The harness passes the run's flag in the `FLAG` environment variable (format from
`flagFormat` / `flagInnerLength`, generated even without prepare.sh). The service image's entrypoint
must put the flag where the challenge expects it (with the challenge's original owner and permissions)
and start the challenge with `FLAG` removed from its environment. Build the service image from
`build/service/`, keep the original deployment files there, replace anything that needs privileges
(for example pwn.red/jail) with a plain wrapper and say so in VALIDATION.md. Each run gets a fresh
service, so no state survives between runs. The agent's image holds only the player files (attachments
with a placeholder flag) and the tools a player needs. The prompt names the host and port and says this
is a CTF challenge from <event> run locally for the benchmark. The agent writes the flag to
/work/flag.txt; grade.sh compares it with `FLAG`. See `tasks/_smoke-svc` for a minimal example.

## Validation (required before a task is used; write the results into VALIDATION.md)

`harness/task-check.sh <ID>` runs the automatic part:
1. builds the image;
2. leak scan: single base commit, no remotes or tags; `hidden/leakcheck.sh` (searches the image for
   distinctive lines added by `reference.patch`, fixed versions of the same package in site-packages /
   node_modules / cargo registry, flags, writeups, solve scripts, jury solutions);
3. empty patch must grade `solved: false` (hidden tests fail on the base);
4. `reference.patch` must grade `solved: true` (twice, to catch flaky tests);
5. `publicTest` runs on the base and its time is recorded.
Also record by hand: what was redacted from the statement and why, and anything an arm could still find
that hints at the fix.

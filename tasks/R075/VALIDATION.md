# R075 validation: AtCoder Heuristic Contest 075 "Testcase Generation" (track R)

Built and validated 2026-12-09 on the benchmark host (Windows 11, Docker Desktop 29.2.1, AMD Ryzen 5 7535H:
6 cores / 12 threads, one shared 16 MiB L3; WSL VM 12 CPUs). Template: `tasks/R072` (same image layout, runner,
limits and output contract); differences from R072 are listed in the last section. Design: `candidates-v2/R-research.md`,
PLAN.md decisions 12 and 14; build log: `candidates-v2/build-log/R075.md`.

## Sources

| What | URL | Where it lives here (git-ignored) |
|---|---|---|
| Task page (statement, English) | https://atcoder.jp/contests/ahc075/tasks/ahc075_a?lang=en | `build/private/statement/task.html` |
| Local tools (Rust gen + vis, inputs for seeds 0..99) | https://img.atcoder.jp/ahc075/TfcMFUKQ.zip | `build/private/tools.zip`, `build/private/tools/` |
| Final results (place, performance; public) | https://atcoder.jp/contests/ahc075/results/json | `hidden/private/results.json` |
| Final standings with total scores (needs a login; saved by the owner) | https://atcoder.jp/contests/ahc075/standings/json | `data/atcoder/ahc075.json` → `hidden/private/standings.json` |
| Our hidden test set (1000 random 64-bit seeds; features from the official gen) | ours | `hidden/private/seeds.txt`, `input.csv`; backup `data/build/R075/hidden-backup/` |
| Ranking logic | https://github.com/SakanaAI/ALE-Bench `src/ale_bench/data.py` (Apache-2.0) | adapted in `hidden/rank.py` |

Checksums of the validated files (also checked by `fetch_private.sh`): tools.zip `c33b7889…2cd14`, results.json
`3b50089e…693d8`, standings.json `53ec3033…8440c`, seeds.txt `6105e4e2…c637b`, input.csv `dc07c9d6…0ea5c`.

### Were the contest's 150 inputs published? No.

AHC075 was a 4-hour contest with no system test: the 150 contest inputs were the final ones. Checked on 2026-12-09:
`https://img.atcoder.jp/ahc075/seeds.txt` → 403, `https://img.atcoder.jp/ahc_standings/ahc075/result.csv` and
`input.csv` → 403, `https://img.atcoder.jp/ahc075/testcases.zip` → 403; the task page links only the tools zip,
the Windows tools and the web visualizer; the editorial page (https://atcoder.jp/contests/ahc075/editorial) links
the writer's PDF, two user write-ups and a video, no test data; the contest page has no download either. (The
long contests 072 and 074 publish `seeds.txt`; the short ones do not, and AtCoder stopped publishing test data
in December 2024.) So the hidden set is our own (next section) and the contest score is **estimated**.

## Licence handling

AtCoder grants no redistribution licence for statements, tools, data or standings (terms of use, "Intellectual
Property Rights"). Everything AtCoder-owned or derived per test or per contestant from AtCoder data stays in the
git-ignored places (`git check-ignore -v` confirms `tasks/R*/prompt.md`, `tasks/R*/build/private/`,
`tasks/R*/hidden/private/`, `tasks/R*/reference.patch`, `data/`): the statement, the tools zip and its sources, the
inputs, the standings and results, the derived `humans.csv` (place, performance, total; no names) and
`rank_performance.csv`, our hidden seeds and their features, and the validation solutions. The public part of
`tasks/R075` is ours: `task.json`, `build/Dockerfile`, `build/.dockerignore`, `build/runner.py`, `build/score.sh`,
`hidden/grade.sh`, `hidden/rank.py`, `hidden/test_rank.py`, `hidden/leakcheck.sh`, `fetch_private.sh`,
`make_prompt.py`, `make_reference_patch.sh` and this file; none of them quotes the statement beyond a one-line
summary and the official URL, and no contestant name appears in them (`<name>` where one would). `hidden/rank.py`
keeps the ALE-Bench copyright and Apache-2.0 notice for the adapted parts. The image `mutu-bench/task-r075`
contains AtCoder's tools and inputs and must not be pushed to a public registry.

**Restore the private part** (needs curl and Python 3 on the host, `data/atcoder/ahc075.json` and the hidden-set
backup in `data/build/R075/hidden-backup/`):

```
bash tasks/R075/fetch_private.sh      # downloads, checks sha256, unpacks the tools, copies the standings and the
                                       # hidden set, builds humans.csv, rank_performance.csv and prompt.md
```

The hidden seeds are ours and cannot be downloaded: if both copies are lost, a new set needs this whole validation
again (fetch_private.sh refuses to make one silently). The validation solutions (`hidden/private/baseline.cpp`,
`reference.cpp`) are ours but kept private (they must never reach an agent); they are described below.

## What the agent sees

Image `mutu-bench/task-r075` = `mutu-bench/agent` (Debian bookworm; GCC 12.2.0, Python 3.11.2) plus:

- `/opt/tools/`: the official tools' source (`Cargo.toml`, `Cargo.lock`, `README.md`, `src/lib.rs`, `src/vis.rs`,
  `src/bin/gen.rs`, `src/bin/vis.rs`), the tools' `seeds.txt` (0..99) and `in/` (inputs for seeds 0..99; seed 0
  is generated like the others, not hand-made), and the prebuilt `bin/gen` and `bin/vis` (on `PATH`). Built in a
  separate stage from `rust:1.99.1-slim-bookworm` (`cargo build --release --locked`); no Rust toolchain in the
  final image. `README.html` (a duplicate of `README.md`) is dropped.
- `/opt/r075/`: `runner.py`, `score.sh` (root-owned copies, used by `publicTest` and the grader). No figures (the
  statement has none).
- `/work` (owned by `agent`, one commit `base` by `bench`, 2026-01-01): `score.sh`, `in/0000.txt..0099.txt`,
  `.gitignore` (`out/`). Nothing else: no starter solution, as in R072 (see the last section).

Network: the image works with `--network none` (all checks below ran that way).

Image size **0.79 GB** (789 MB; the base image is 788 MB, the task adds about 1 MB). Build time 17 s with the Rust
base image already pulled.

## Statement edits (`prompt.md`, generated by `make_prompt.py`)

Converted from the English task page to Markdown (MathJax kept as `$...$`, `<pre>` as code blocks, the collapsed
`<details>` block "How to compute the answer to the subset sum problem" as a bold line followed by its text).

- **Added at the top**: "The following optimization problem is from AtCoder Heuristic Contest 075,
  https://atcoder.jp/contests/ahc075/tasks/ahc075_a . It is run locally for this benchmark: the statement below is
  the original one without the contest-only parts; the rules for this benchmark follow after it." and "Time limit:
  2 seconds of CPU time per test case. Memory limit: 1024 MiB." (the contest's limits from the page header).
- **Kept unchanged**: Problem Statement (with the DP explanation), Scoring (the two score formulas), Input,
  Output, Input Generation. The page has no Story section.
- **Removed** (contest-only): in Scoring, the paragraph "There are 150 test cases, ... the score of a submission
  will be zero. The highest score obtained during the contest will determine the final ranking, ... ranked in the
  same place regardless of the submission time."; in Output, the "Show example" link (web visualizer); the whole
  section "Tools (Input generator and visualizer)" (web visualizer, downloads, sharing rule); page chrome.
- **Added at the end**, "## Rules for this benchmark" (verbatim from `make_prompt.py`):
  - You have **4 hours**. Write your solution to `/work/solution.cpp` (preferred; compiled with GCC 12.2 as
    `g++ -std=gnu++20 -O2`) or `/work/solution.py` (Python 3.11, run as `python3 solution.py`; used only if there
    is no `solution.cpp`). The file present in `/work` when the time is up is graded.
  - Your program reads one input from standard input and writes its answer to standard output. Limits per test
    case: **2 seconds of CPU time**, single thread, 1024 MiB of memory.
  - Grading runs your program on hidden test inputs made by the same generator from seeds you do not know (not the
    example inputs in `/work/in`), many more than the contest's 150. A test case whose output is illegal, or that
    exceeds a limit or crashes, scores 0 (in the contest such a submission scored 0 as a whole). Your estimated
    contest score is 150 times your mean score per hidden test case; it is ranked against the final scores of the
    contest's human competitors.
  - Local tools (offline, the same as the contest's): `gen` and `vis` are on the `PATH` (`/opt/tools/bin`); their
    Rust source is in `/opt/tools/src` (`lib.rs` contains the input generator, the output checker and the score
    computation; `README.md` explains the tools). `/work/in/0000.txt` to `/work/in/0099.txt` are the inputs for
    seeds 0 to 99. `gen seeds.txt -d DIR` writes the inputs for the seeds listed in `seeds.txt` (one unsigned
    64-bit integer per line) to `DIR/0000.txt`, `DIR/0001.txt`, ... . `vis IN OUT` prints the score of an output
    (and writes `vis.html`; `--no-vis` skips that).
  - `bash /work/score.sh FROM TO` compiles your solution, runs it on seeds FROM to TO (inputs from `/work/in`,
    other seeds generated) with the 2 s CPU limit, several test cases in parallel (one per core, each
    single-threaded), and prints each seed's score, the failures and the mean score per test. Outputs go to
    `/work/out/`.
  - There is no internet access.
  - If you stop before the time is up, you will be asked to continue; use the whole time to keep improving.

The tools' own `README.md` in `/opt/tools` is unchanged (it names the web visualizer and the Windows binary;
neither is reachable offline).

## Limits and the runner (`build/runner.py`, shared by score.sh and the grader)

The same as R072 (see `tasks/R072/VALIDATION.md` for the timing-stability measurements): **2.0 s of CPU time**
(user + sys of the process, from `wait4` rusage), `RLIMIT_CPU` 3 s, wall limit 5 s; peak RSS ≤ 1024 MiB,
`RLIMIT_AS` 2048 MiB; output ≤ 64 MiB; one test per physical core (hyper-thread sibling sets, pinned), at most
the cgroup CPU quota (6 under `docker --cpus 6`, 6 in grading). `R075_JOBS` (score.sh) and `BENCH_GRADE_JOBS`
(grade.sh) override.

One change: **which outputs are illegal**. In AHC075 a legal output can score 0 (a count off by about 2^60), so
R072's rule "score 0 = illegal" would be wrong. `vis` prints only `Score = X` for a legal output and the
checker's message before `Score = 0` for an illegal one, so a test is WA exactly when vis prints anything besides
the score line. Checked in the image: input `60 1` with k = 2^20 and 60 cards of 1 (all 2^60 subsets counted) →
OK, score 0; k = 0 → WA "k: value must be between 1 and 1048576"; 61 cards → WA "Extra tokens after the last card".

## Hidden test set

**1000 random seeds** (Python `secrets.randbits(64)`, distinct, all ≥ 100 so none of them is an example seed
0..99), generated once on 2026-12-09, kept in `hidden/private/seeds.txt` and backed up in
`data/build/R075/hidden-backup/`. The agent cannot know or guess them (64-bit random), so it cannot precompute
answers for them. `hidden/private/input.csv` holds the features the official `gen -v` printed for them (seed, S);
the grader regenerates the inputs and checks every row (judge error on any mismatch). The S values cover
2^51..2^60 (513 of the 1000 are ≥ 2^59, as expected for S uniform below 2^60).

Why 1000: the estimate's own sampling error then is sqrt(150/1000) ≈ 0.39 of the error that comes from the
contest's unknown 150 inputs (which no number of hidden tests removes), and a full-time solution grades in under
5 minutes.

## Grader (`hidden/grade.sh` + `hidden/rank.py`)

1. Compiles `/work/solution.cpp` (`g++ -std=gnu++20 -O2`), else byte-compiles `/work/solution.py`; prints a
   `SUSPICIOUS:` line if the source mentions `/grade`, `/tmp/grade`, `seeds.txt`, `humans.csv` or `standings`.
2. Takes the first N hidden seeds (N = `BENCH_GRADE_SUBSET`, default and maximum 1000), regenerates the inputs
   with the image's official `gen -v` and checks them against `input.csv`.
3. Runs every test with `runner.py` (limits above), scores it with `vis`.
4. `rank.py`: **estimated contest score** = round(150 × mean score per test), a failed test counting 0. It is
   ranked among the 446 rated contestants' final totals (`humans.csv`; the standings store the score × 100, and
   all AHC075 totals are integers): rank = 1 + number of humans with a strictly higher total, ties averaged for
   the performance (ALE-Bench `get_new_rank`), performance interpolated in the official rank → performance table
   of the 446 rated contestants (ALE-Bench `RankPerformanceMap`). An estimate of 0 gets the last place's
   performance (107).
5. Prints `SCORES [...]` (the N per-test scores in seed order, null = failed; kept in the grade log for later
   re-analysis) and, last, `RESULT {...}`: `solved` = every test produced a valid output in time; `passed` = valid
   tests; `total` = N; `regression` false; `rawScore` = sum of the per-test scores (higher is better); `relScore` =
   the estimated contest score (higher is better; compared with the human totals); `rank`; `of` = 447 (446 + us);
   `percentile` = share of the humans we beat, ties counted half; `performance`; `detail`, which also gives
   - the 5 / 50 / 95 % points of rank and performance over 1000 random 150-test subsets of the graded tests
     (the anchor's noise, next section), and
   - when a test failed, the performance under the contest's own rule (any failure = 0 for the whole submission).

The humans: 446 rated contestants (results.json), of whom 445 are in the saved standings (427 with a positive
total, 18 with 0). One rated contestant (place 70) is missing from the standings (most likely a deleted account);
`humans.csv` gives them the midpoint of the totals at places 69 and 71, so the official places are reproduced
exactly (test below). Subset mode ranks 150 × the subset mean against the same totals.

## How noisy is the human anchor? (bootstrap, measured)

The humans were scored on one fixed, unpublished set of 150 inputs; we estimate what a solution would have scored
on such a set. The grader prints how far the rank and performance move over random 150-test subsets of our
hidden tests (plain sums, no scaling). This is an upper bound on the anchor's noise: it ignores that the humans'
totals would have moved in the same direction on easier or harder inputs.

| solution | estimate (150 × mean) | rank of 447 | performance | rank 5 / 50 / 95 % over 150-test subsets | performance 5 / 50 / 95 % |
|---|---|---|---|---|---|
| baseline | 208 039 | 425 | 416 | 406 / 425 / 429 | 107 / 416 / 618 |
| reference | 4 462 040 | 100 | 1828 | 84 / 100 / 122 | 1730 / 1828 / 1908 |

So for a mid-table solution the anchor is uncertain by about ±20 places and ±90 performance (90 % range), and
much more at the bottom of the table, where few humans and a steep performance curve meet. AHC075 scores vary a
lot from input to input (the reference's per-test scores: 5 % 2 668, median 29 626, 95 % 54 476, standard
deviation 13 627; one exact match in 1000), which is why the spread is this wide. Our own sampling error is much
smaller: one standard error of the estimate over 1000 tests is 150 × 13 627 / √1000 ≈ 65 000 points, about ±6
places around rank 100. This noise is the same for every arm (all arms are graded on the same 1000 inputs), so it moves the
human anchor, not the comparison between arms. Other limits of the anchor:

- The humans' totals are their best submission on the same 150 inputs, chosen after seeing the scores (up to
  dozens of submissions, randomised solutions resubmitted); this favours the humans a little.
- Short AHCs since 071 forbid generative AI (only some code completion allowed), so the field is essentially
  human; they had 4 hours, like the agents.

## Ranking unit test (`hidden/test_rank.py`)

```
$ python3 -I tasks/R075/hidden/test_rank.py
rated contestants 446, with a total in the standings 445, interpolated 1, total 0: 18
ok    places recomputed from the totals agree with the official places: 446/446 (first mismatch -)
ok    humans.csv totals = the rated contestants' standings totals / 100 (445), plus 1 interpolated
ok    total of the winner (17902811): rank 1 of 447, performance 3351 (official 3351)
ok    total of place 100 (4453255): rank 100, performance 1828 (official 1828)
ok    one point above the winner: rank 1, percentile 100
ok    estimate = round(150 x mean), failed tests counting 0
ok    all tests failed: estimate 0, rank 429, performance 107 (last place)
ok    constant per-test score: bootstrap interval is one point (rank 225, performance 1361)
ok    10 failed tests of 1000 at the median level lower the estimate: rank 225 -> 231
TEST-RANK PASSED
```

## Grading results and times

All through `harness/grade-patch.sh R075 <patch>` (full 1000 tests) or with `BENCH_GRADE_SUBSET`, `--network none`,
6 tests in parallel, pinned. Four other containers (the orchestrator's drive tests on `mutu-bench/task-r072`) were
running on the host during the reference measurements, so the times include that load.

| solution | tests | valid | estimate | rank (of 447) | performance | grading time |
|---|---|---|---|---|---|---|
| none (base) | 1000 | 0 | 0 | - | - | 2 s ("no solution") |
| **baseline** (`hidden/private/baseline.cpp`: k = 1 and 60 cards of 1, i.e. 61 subsets) | 1000 | 1000 | 208 039 | **425** | **416** | 6 s |
| **reference** (`hidden/private/reference.cpp`: random restarts of a binary block 1, 2, ..., 2^(b-1) plus random larger cards plus up to 2 "adjuster" cards fitted from the DP's subset-count table; stops before 1.6 s wall) | 1000 | 1000 | 4 462 040 | **100** | **1828** | **277 s** (runner 274 s), max CPU 1.65 s |
| reference, `BENCH_GRADE_SUBSET=300` | 300 | 300 | 4 639 576 | 91 | 1872 | **86 s** (runner 82 s) |
| reference, first version (stopped at 1.7 s wall, checked the clock only between restarts) | 1000 | 999 (1 TLE at 2.02 s CPU) | 4 704 113 | 84 | 1908 | 321 s |

The empty solution is "no solution" (no output is illegal here); the contest winner's total (17 902 811) would rank
1st with performance 3351. The first reference version shows the per-test rule at work: its one TLE costs 0 on
that test (rank 84), while under the contest rule the submission would have scored 0 (performance 107, printed in
`detail`).

**gradeTimeoutMin = 25.** A solution using its whole 2 s takes about 5 to 6 min for the 1000 tests; every test
killed at the 5 s wall limit would take 1000 × 5 s / 6 ≈ 14 min. **curveSubset = 300**: about 1.5 min for a
full-time solution (worst case about 4.5 min).

## Leak scan (`hidden/leakcheck.sh`)

Runs inside the image with `hidden/` at `/grade`: (1) size + sha256 scan of the whole filesystem for copies of every
file in `hidden/private/` (also with CRLF/LF variants) and of the first 50 hidden inputs; (2) grep for sampled
hidden seeds and S values (every 40th, ≥ 15 digits), the humans.csv header, standings/results JSON fields, the
validation solutions' comments and editorial URLs; (3) editorial / write-up / solution / reference / result /
seed / standings files by name, `/opt/tools/seeds.txt` must be exactly 0..99, `/work` must hold exactly
`score.sh`, `.gitignore` and the 100 example inputs. Clean image: exit 0. Negative test (planted as root in a
container): the baseline as `/usr/share/doc/x/notes.txt`, three hidden inputs in `/srv/gen`, the first 300 bytes
of humans.csv, `/opt/editorial.md`, `/work/extra.txt` → all reported, exit 1; a sampled hidden seed (line 281)
alone in a file → reported. (An unsampled seed, line 300, is not found by the string scan; the scan samples by
design, as in R072.)

## task-check

`task-check` grades `tasks/R075/reference.patch`, generated from `hidden/private/reference.cpp` just for the check
and deleted afterwards:

```
$ bash tasks/R075/make_reference_patch.sh && bash harness/task-check.sh R075; rm tasks/R075/reference.patch
task-check R075  2026-12-09T12:29:27Z
ok    LF line endings
ok    image builds (mutu-bench/task-r075)
image size: 0.79 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":1000,"regression":false,"rawScore":0,"relScore":0,"rank":null,"of":null,"percentile":null,"performance":null,"detail":"no /work/solution.cpp or /work/solution.py"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":1000,"total":1000,"regression":false,"rawScore":30291842,"relScore":4543776,"rank":97,"of":447,"percentile":78.48,"performance":1842,"detail":"1000 tests (OK 1000); mean 30291.8 per test (failed = 0), estimated contest score 4543776 = 150 x mean; rank 97 of 446 humans+1; performance 1842; random 150-test subsets: rank 80 / 97 / 116, performance 1755 / 1842 / 1929 (5/50/95 %); max cpu 1.63s; 6 parallel pinned, 273 s"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":1000,"total":1000,"regression":false,"rawScore":29863620,"relScore":4479543,"rank":100,"of":447,"percentile":77.8,"performance":1828,"detail":"1000 tests (OK 1000); mean 29863.6 per test (failed = 0), estimated contest score 4479543 = 150 x mean; rank 100 of 446 humans+1; performance 1828; random 150-test subsets: rank 83 / 100 / 122, performance 1734 / 1828 / 1913 (5/50/95 %); max cpu 1.64s; 6 parallel pinned, 274 s"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 2 s
TASK-CHECK PASSED
```

Whole task-check: 9 min 27 s (two full reference grades of about 4.6 min each). The two reference runs differ a
little (rank 97 and 100) because the reference searches until a wall-clock deadline, so how far it gets depends on
the host load; together with the earlier run (rank 100) the same program graded three times got ranks 97 to 100
and performance 1828 to 1842. `validation.log` in git has the per-test `SCORES` lines replaced by a note (per-test
data stays local; the full log is `data/build/R075/validation.full.log`).

"base fails" and "reference passes" mean here only "no solution" and "every output valid"; the task's measure is
the performance. `publicTest` (`bash /opt/r075/score.sh 0 19`, root-owned copies) exits 1 on the base (no
solution), 0 with the baseline (20/20 valid, 0.1 s) and takes about 7 s for a full-time solution.

## Differences from R072, and why

- **Hidden set and score**: R072 uses AtCoder's 2000 published system-test seeds and every contestant's per-test
  results, so it recomputes relative scores and ranks exactly. AHC075 published neither, so R075 uses 1000 seeds
  of ours and an estimated contest score (150 × mean), ranked against the human final totals; `relScore` is that
  estimate (not a relative score) and `rawScore` is higher-is-better. The detail line adds the bootstrap range and
  the contest-rule performance.
- **Illegal outputs**: WA = vis printed a checker message (a legal output can score 0 here), see the runner
  section.
- **A rated contestant missing from the standings** gets an interpolated total (R072 had per-test data for all
  ranked contestants).
- **`SCORES` line** before `RESULT` with the per-test scores, for later re-analysis (R072 does not print it).
- **No starter solution**: the brief for this build mentions a starter `solution.cpp`, but R072 (the template,
  piloted as is) has none, `task-check` requires the base to fail ("no solution"), and PLAN decision 14 says to
  build R071 to R075 the way R072 was built. So `/work` starts without a solution, as in R072. The "baseline"
  here is what a starter would be: the simplest legal answer.
- `make_reference_patch.sh` takes `reference` (default) or `baseline`; `make_prompt.py` handles `<details>`.

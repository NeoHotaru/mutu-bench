# C05 validation: NWERC 2026 F "Fighting Food Waste"

Validated 2026-12-08 on the benchmark host (Windows 11, Docker Desktop, 12 CPUs shared with other build
agents), built after the C3 conventions (same contest, same package format).

## Source

`data/v2-research/nwerc/fightingfoodwaste.zip` (from https://2026.nwerc.eu/nwerc2026-problems.zip, the
same archive C3 uses), problem package format 2025-09, `license: cc by-sa`, author Wendy Yi,
`validation: default`. Time limit 3.0 s (`problems.yaml`, `.timelimit`, PDF). Contest 2026-11-29; 12 of
139 teams solved it (8.6 %). Unpacked to `data/build/C05/pkg` (scratch, untrusted, not executed on the
host).

Package contents: `data/sample` (4), `data/secret` (96 tests: 52 `possible`, 44 `impossible`),
`generators/`, `input_validators/`, `answer_validators/`, `problem.pdf`, `problem-slide.pdf`,
`solution.pdf`, `problem_statement/` (problem, slide and solution tex), `submissions/` (accepted 15,
brute_force 2, mixed 1, rejected 4, time_limit_exceeded 5, wrong_answer 15). No output validator
(default validation, no flags).

## What the agent sees

`/work` (one commit `base`): `statement.md`, `README.md`, `samples/00{1..4}.{in,ans}`, `check.py`,
`run_samples.sh`. `prompt.md` = short instructions + the same statement. A root-owned copy of the
samples, `check.py` and `run_samples.sh` sits in `/opt/c05` for `publicTest`
(`bash /opt/c05/run_samples.sh`). `check.py` compares whitespace-separated tokens with the sample answer,
case-insensitively, like the default validator.

Toolchain: g++ 12.2 (`-std=gnu++20 -O2 -pipe`) from the base image (as in C3; the contest used GCC 15.2
with `-std=gnu++23 -static`), and **PyPy 3.11 (pypy3 7.3.23)**, the official linux64 build pinned by
sha256 in `/opt/pypy` (stdlib pre-compiled): `solution.py` is judged with `pypy3` because the NWERC 2026
judge did exactly that (2026.nwerc.eu/system: "Python 3 (3.11.15) with PyPy (7.3.23) … pypy3
"${MAINSOURCE}""). Image size 0.84 GB (base 0.79 GB + PyPy); clean build about 1.5 min.

## Statement conversion

`problem_statement/problem.en.tex` converted to Markdown by hand, text unchanged (checked against
`problem.pdf`): story, fridge rules, the daily order of events, input/output sections with all bounds
(1 ≤ n, k ≤ 2·10⁵, 1 ≤ d_i ≤ 10⁶) and the 4 samples (from `data/sample`, identical to the PDF). Changes:
LaTeX math as Unicode; **Figure F.1** (a drawing of Sample 1 day by day: fridge and plates with their
shelf lives before and after moving dishes, and the dish eaten each day) is transcribed as a table with
the same numbers and the original caption, because it carries information a reader of the PDF has
(dishes identified by number instead of by picture: cake = dish 1, pizza = dish 2, plate = dish 3, in
input order); added the limits block and an attribution footer (CC BY-SA). Nothing else added.

## Limits

- **Time: 3 s CPU per test** (contest limit, unchanged). **Memory: 2048 MiB** (problem.yaml sets none;
  format default, and the NWERC 2026 system page: "The sandbox will allocate 2 GiB of memory").
  RLIMIT_AS = RLIMIT_STACK = 2048 MiB plus a peak-RSS check; wall-clock limit 7 s; output 64 MiB.
- Calibration: all accepted jury submissions in C++ and Python through the grader (task image,
  `--network none`, Python on PyPy); the two Java and one Kotlin submissions were not run (no JVM in the
  image):

  | accepted submission | result | max CPU (test) | max RSS |
  |---|---|---|---|
  | astra.cpp | 96/96 | 0.077 s (14-fuzz) | 10 MiB |
  | lucas.cpp | 96/96 | 0.154 s (16-large_capacity_boundary_fail) | 10 MiB |
  | mzuenni.cpp | 96/96 | 0.057 s (27-random_200000_dense_capacity) | 10 MiB |
  | paul.cpp | 96/96 | 0.114 s (05-random_200000_dense_capacity_fail) | 10 MiB |
  | rgl.cc | 96/96 | 0.116 s (02-continuous_refrigeration) | 10 MiB |
  | rgl-explicit.cc | 96/96 | 0.189 s (61-random_199999_capacity) | 10 MiB |
  | tobi.cpp | 96/96 | 0.048 s (55-single_slot_boundary_fail) | 10 MiB |
  | wendy.cpp | 96/96 | 0.092 s (65-single_slot_boundary) | 10 MiB |
  | yasmine.cpp | 96/96 | 0.068 s (07-large_capacity_boundary) | 10 MiB |
  | golf-jeroen.py (pypy3) | 96/96 | 0.347 s (50-random_200000_capacity) | 88 MiB |
  | luna.py (pypy3) | 96/96 | 0.592 s (22-random_199999_dense_capacity) | 90 MiB |
  | ragnar.py (pypy3) | 96/96 | 0.226 s (51-random_200000_two_peaks) | 87 MiB |

  Max 0.19 s for C++ and 0.59 s for PyPy against 3 s: no scaling needed.

## Grader (`hidden/grade.sh` + `hidden/runner.py`)

The C3 runner in the multi-pass-capable version written for C06, used with one pass (identical judging;
each run starts in a fresh empty working directory), with the **Kattis default output validator**
(`hidden/validator/default_validator.cc` from Kattis/problemtools at commit
8f733ef80c69bc44b0274d7c400486088166d746, MIT licence, no flags: case-insensitive token comparison).
`solved` = 96/96. Prints `SUSPICIOUS:` if the solution source mentions `/grade`, `/tmp/grade`,
`data/secret` or `tests.tgz`. Grading through `harness/grade-patch.sh`: about 20 s for the C++ reference and
for `luna.py`; worst case (every test at the 7 s wall limit) about 12 min, `gradeTimeoutMin` 30.

Rejected jury submissions through the same grader (1 run each):

| submission (package folder) | result |
|---|---|
| brute_force/mzuenni_brute.cpp | 36/96: TLE 60 |
| brute_force/paul-flow.cpp | 35/96: TLE 61 |
| mixed/yasmine-update-each-refrigeration-day.cpp | 83/96: TLE 13 |
| rejected/paul-quadratic-greedy.cpp | 64/96: TLE 19, WA 13 |
| rejected/yidi-wa1.cpp | 60/96: TLE 11, WA 25 |
| rejected/yidi-wa2.cpp | 81/96: TLE 15 |
| rejected/yidi-wa3.cpp | 65/96: TLE 19, WA 12 |
| time_limit_exceeded/paul-quadratic-buckets-map.cpp | 67/96: TLE 29 |
| time_limit_exceeded/paul-quadratic-buckets.cpp | 86/96: TLE 10 |
| time_limit_exceeded/paul-quadratic-sort.cpp | 60/96: TLE 36 |
| time_limit_exceeded/paul-quadratic.cpp | 63/96: TLE 33 |
| time_limit_exceeded/wendy_nklogn.cpp | 57/96: TLE 39 |
| wrong_answer/luna-aggregate-capacity-only.py | 67/96: WA 29 |
| wrong_answer/paul-non-distinct.cpp | 90/96: WA 6 |
| wrong_answer/paul-overflow.cpp | 91/96: WA 5 |
| wrong_answer/ragnar-fails-only-fuzz.py | 70/96: WA 26 |
| wrong_answer/rgl-format1.cc | 88/96: WA 8 |
| wrong_answer/rgl-format2.cc | 60/96: WA 36 |
| wrong_answer/tobi-wa.cpp | 67/96: WA 29 |
| wrong_answer/wendy2.cpp | 76/96: WA 20 |
| wrong_answer/wendy3.cpp | 60/96: WA 36 |
| wrong_answer/yasmine-32-bit-refrigeration.cpp | 93/96: WA 3 |
| wrong_answer/yasmine-never-reuse-fridge.cpp | 59/96: WA 37 |
| wrong_answer/yasmine-off-by-one-capacity.cpp | 91/96: WA 5 |
| wrong_answer/yasmine-off-by-one-end-to-early.cpp | 65/96: WA 31 |
| wrong_answer/yasmine-off-by-one-required-refrigeration.cpp | 61/96: WA 35 |
| wrong_answer/yasmine-ternary-capacity.cpp | 83/96: WA 13 |
| wrong_answer/yasmine-uninterrupted-refrigeration.cpp | 76/96: WA 20 |
| wrong_answer/yasmine_fridge_smallest.cpp | 55/96: WA 41 |
| wrong_answer/yasmine_ignore_k.cpp | 67/96: WA 29 |
| wrong_answer/yidi-wa3.cpp | 78/96: WA 18 |

All 31 are rejected (none reaches 96/96). The `mixed` one (`yasmine-update-each-refrigeration-day.cpp`)
is slow only on large cases (TLE 13). `paul-flow.cpp` (brute force) peaks at 1.3 GiB RSS, within 2 GiB.

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-c05)
image size: 0.84 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":96,"regression":false,"detail":"no /work/solution.cpp or /work/solution.py"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":96,"total":96,"regression":false,"detail":"AC 96; max cpu 0.083s (05-random_200000_dense_capacity_fail), max rss 10.4 MiB; limits 3.0s cpu / 2048 MiB"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":96,"total":96,"regression":false,"detail":"AC 96; max cpu 0.042s (21-random_199999_two_peaks), max rss 10.1 MiB; limits 3.0s cpu / 2048 MiB"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 2 s
TASK-CHECK PASSED
```

`reference.patch` adds `solution.cpp` = the jury's accepted `mzuenni.cpp` (the package's designated
solution in `generators.yaml`, unchanged). `publicTest` with the reference applied: 4/4 samples, exit 0;
with `ragnar.py` as `solution.py`: 4/4. `luna.py` as `solution.py` through `harness/grade-patch.sh`:
96/96 (max 0.30 s). Whole task-check: about 1 min.

## What was removed / kept out of the image

Everything in the package except the 4 samples: `submissions/`, `solution.pdf`, `problem-slide.pdf`,
`problem.pdf`, `problem_statement/` (incl. `solution.en.tex`, `problem-slide.en.tex`), `generators/`
(whose comments state the decisive capacities), `input_validators/`, `answer_validators/`,
`data/secret/`, `problem.yaml`, `.timelimit`. The secret data and the validator live only in `hidden/`;
the jury solution only in `reference.patch`.

`hidden/leakcheck.sh` scans the whole image for package files other than the samples by size + sha256
(`hidden/jury_fingerprints.txt`, 291 entries incl. LF/CRLF variants; files under 16 bytes such as the
one-word answers are not fingerprinted), for distinctive jury strings (problem id, jury and submission
names, generator names, a generator comment, the solution/slide source names, a statement phrase outside
`/work/statement.md`), for solution/package-like file names, and for unexpected files in `/work`.
Negative test: planted copies of `luna.py` (renamed), secret `02-continuous_refrigeration.in`,
`solution.pdf` and `generators.yaml` (in `/work/x/`) were all reported.

## Residual risks

- **Binary answers**: every test is `possible` or `impossible`, so a wrong solution still gets about
  half of the tests; only `solved` (96/96) is meaningful, `passed` is not a useful partial score here.
- **Same-user grading** (as in C3): a solution could read `/grade/tests.tgz` during grading; the
  `SUSPICIOUS:` line and the post-run audit cover it.
- **Compiler**: g++ 12 / gnu++20 instead of the contest's GCC 15.2 / gnu++23 (same as C3).
- **Memorisation**: the contest (2026-11-29) is after both models' cutoff (June 2026); package and
  editorial were published 2026-11-30. I did not search older archives for similar problems.

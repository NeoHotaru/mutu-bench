# C3 validation: NWERC 2026 G "German Bureaucracy"

Validated 2026-12-08 on the benchmark host (Windows 11, Docker Desktop 29.2.1, 12 CPUs, 15.2 GiB VM).

## Source

`data/nwerc2026-problems.zip` → `germanbureaucracy.zip` (problem package, spec 2025-09, CC BY-SA,
author Nils Gustafsson). Contest 2026-11-29; 30/139 teams solved it. Unpacked to a scratch folder
outside `tasks/`.

## What the agent sees

`/work` (one commit `base`): `statement.md`, `README.md`, `samples/001-004.{in,ans}`, `check.py`,
`run_samples.sh`. `prompt.md` = short instructions + the same statement. A root-owned copy of
`samples/`, `check.py` and `run_samples.sh` sits in `/opt/c3` for `publicTest`
(`bash /opt/c3/run_samples.sh`), so a candidate that edits the workspace copies cannot fake it.

Toolchain: g++ 12.2 (`-std=gnu++20 -O2 -pipe`), Python 3.11.2 (`python3`, no extra packages), both
from the base image. Image size 0.79 GB (= base image; the task adds a few KB).

## Statement conversion

`problem_statement/problem.en.tex` converted to Markdown by hand, text unchanged: story, both legal
provisions, input/output sections, constraints (3 ≤ h, w ≤ 1000, at least one water cell), the
"it can be proven / any valid answer" sentences, and all 4 samples (copied from `data/sample`,
identical to `generators.yaml` and to `problem.pdf`). Changes: LaTeX math written as Unicode
(`h × w`, `≤`); the decorative pond photo replaced by a one-line note with its CC BY-SA credit;
added the limits block (time limit as printed in the PDF, plus the memory limit, see below) and an
attribution footer (CC BY-SA). The `.asy` sample figures in the package are not referenced by the
statement and were not used.

## Limits and calibration

- **Time: 3 s CPU per test (contest limit, unchanged).** `.timelimit` and `problems.yaml` say 3.0 s
  (problem.yaml: `time_multiplier 2.0`, `time_safety_margin 1.5`). All 4 accepted jury C++ solutions,
  run with the task's own runner in a scratch container (task image, `--network none`) on all 134
  tests, twice:

  | jury solution | max CPU over 134 tests (run 1 / run 2) | max RSS |
  |---|---|---|
  | astra.cpp | 0.016 / 0.020 s | 9.6 MiB |
  | lucas.cpp | 0.041 / 0.045 s | 9.7 MiB |
  | mzuenni.cpp | 0.023 / 0.035 s | 9.7 MiB |
  | mzuenni_simple.cpp | 0.023 / 0.019 s | 9.6 MiB |

  Max 0.045 s, so no scaling. For reference, the accepted jury Python solutions on CPython 3.11:
  jeroen 0.21 s, luna 0.34 s, ragnar 0.86 s, solution 0.57 s, tobi 0.67 s (all AC; max RSS 41 MiB).
- **Memory: 2048 MiB.** problem.yaml sets no `limits.memory`, and neither the statement nor
  `contest.yaml` prints one; the 2025-09 package spec says "system default, typically 2048 MiB",
  which is also DOMjudge's default. Enforced as RLIMIT_AS = RLIMIT_STACK = 2048 MiB plus a peak-RSS
  check.
- Wall-clock limit 7 s (2 × TL + 1) for programs that sleep or block; output limit 64 MiB.

## Grader (`hidden/grade.sh` + `hidden/runner.py`)

Compiles `solution.cpp` (preferred) or byte-compiles `solution.py`, unpacks the 134 secret tests
(`hidden/tests.tgz`, 145 MB unpacked, 4.3 MB packed), compiles the official output validator
(`hidden/validator/`, unchanged) and runs every test sequentially: CPU time via `wait4` rusage,
verdicts AC / WA / TLE / RTE / MLE / OLE, validator exit 42/43. `passed` = accepted tests,
`solved` = 134/134. It also prints a `SUSPICIOUS:` line if the solution source mentions `/grade`,
`/tmp/grade` or `data/secret`.

Grading time: about 17 s for a C++ solution, 47 s for a Python one (ragnar.py), plus container start.
Worst case (every test runs into the 7 s wall limit) about 16 min, under `gradeTimeoutMin` 25.

Sanity checks of the grader with the jury's rejected submissions (TL 3 s):

| submission (package folder) | result |
|---|---|
| wrong_answer/greedy_snake.cpp | 133/134, WA 1 |
| run_time_error/mzuenni_error1.cpp | 128/134, RTE 6 |
| rejected/strip_dp_k3.cpp | 118/134, WA 16 |
| wrong_answer/tie_breaker.cpp | 115/134, WA 19 |
| time_limit_exceeded/tobi-greedy1.cpp | 82/134, TLE 52 (max CPU 4.18 s) |

The public `check.py` (written for this task, not the jury validator) agrees with the official
validator on all 670 outputs of astra, greedy_snake, tie_breaker, strip_dp_k3 and random on the 134
secret tests (560 accepted, 110 rejected, 0 disagreements).

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-c3)
image size: 0.79 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":134,"regression":false,"detail":"no /work/solution.cpp or /work/solution.py"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":134,"total":134,"regression":false,"detail":"AC 134; max cpu 0.019s (104-random-tile), max rss 9.7 MiB; limits 3.0s cpu / 2048 MiB"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":134,"total":134,"regression":false,"detail":"AC 134; max cpu 0.015s (034-chess-extra), max rss 9.6 MiB; limits 3.0s cpu / 2048 MiB"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 1 s
TASK-CHECK PASSED
```

`reference.patch` adds `solution.cpp` = the jury's accepted `astra.cpp` (CRLF stripped).
`publicTest` with the reference applied: 4/4 samples, exit 0. Whole task-check: 52 s.

## What was removed / kept out of the image

Everything in the package except the 4 sample tests: `submissions/` (11 accepted, 8 rejected,
4 RTE, 1 TLE, 24 WA), `solution.pdf`, `problem-slide.pdf`, `problem.pdf`, `problem_statement/`
(including `solution.en.tex` and `problem-slide.en.tex`), `generators/`, `input_validators/`,
`output_validators/`, `data/secret/`, `problem.yaml`, `.timelimit`. The secret data and the
validator live only in `hidden/`; the jury solution only in `reference.patch`.

`hidden/leakcheck.sh` scans the whole image filesystem for any file of the package other than the
samples by size + sha256 (`hidden/jury_fingerprints.txt`, 351 entries, CRLF and LF variants), for
distinctive jury strings (the validator's typo `reamining`, jury names, `germanbureaucracy`,
`problem-slide`, `solution.en.tex`, rejected-submission names, the statement's names outside
`statement.md`), for solution/package-like file names outside installed packages, and for unexpected
files in `/work`. Negative test: planted copies of `lucas.cpp`, `solution.pdf`, the validator and a
secret `.ans` were all reported.

## Residual risks

- **Grading runs as the same user as the solution**, so a malicious solution could read
  `/grade/tests.tgz` or the unpacked answers during grading. Not preventable without root in the
  grading container; the `SUSPICIOUS:` line and the post-run audit of the solution source cover it.
- **Timing noise**: CPU time on Docker Desktop with other runs in parallel. Margins are large
  (3 s limit vs 0.045 s jury C++, 0.86 s jury CPython).
- **Python is CPython 3.11, not PyPy**; the contest judge's Python is unknown. All 5 jury Python
  solutions pass with at least 3.5x headroom.
- **Memorisation**: the contest (2026-11-29) is after both models' cutoff (June 2026); the package and
  editorial were published 2026-11-30. It is a constructive grid problem; I did not search older
  archives for similar problems, so a model could still know a related construction from earlier
  contests.
- The statement keeps the attribution line (NWERC 2026, author) required by CC BY-SA; it names the
  contest but contains nothing about the solution.

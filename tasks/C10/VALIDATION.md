# C10 validation: UKIEPC 2026 B "Bust Blasting"

Validated 2026-12-08 on the benchmark host (Windows 11, Docker Desktop, 12 CPUs), built after the C3
conventions (statement + sample + own runner, secret data and validator in `hidden/`).

## Source

`data/v2-research/ukiepc2026/bustblasting.zip` (from `ukiepc2026packages.zip`, the official UKIEPC 2026
download folder linked from ukiepc.info), Kattis problem package, `license: cc by-sa`,
`rights_owner: author` (Robin Lee). Contest 2026-10-17; 11 of 360 ICPC teams solved it (3.1 %; 4.2 % of
the 261 teams with at least one solve). Unpacked to `data/build/C10/pkg` (scratch, untrusted, not
executed on the host).

Package contents: `data/sample` (1 test), `data/secret` (8 tests), `generators/`, `input_validators/`,
`problem.pdf`, `problem.txt`, `problem_statement/` (`problem.en.tex`, figure `bust.pdf` + `bust.asy`),
`submissions/accepted` (rgl.cc, generated-n2.cc, generated-n3.cc, bustblasting_mb_n3.java),
`submissions/wrong_answer` (rgl-offbyone.cc, bustblasting_mb_int.java). No output validator (default
validation), no time limit in `problem.yaml`.

## What the agent sees

`/work` (one commit `base`): `statement.md`, `README.md`, `samples/001.{in,ans}`, `check.py`,
`run_samples.sh`. `prompt.md` = short instructions + the same statement. A root-owned copy of the sample,
`check.py` and `run_samples.sh` sits in `/opt/c10` for `publicTest` (`bash /opt/c10/run_samples.sh`), so a
candidate that edits the workspace copies cannot fake it. `check.py` compares whitespace-separated tokens
with the sample answer (the answer is a unique integer), like the default validator.

Toolchain: g++ 12.2 (`-std=gnu++20 -O2 -pipe`) from the base image, and **PyPy 3.11 (pypy3 7.3.23)**,
the official linux64 build pinned by sha256 and installed in `/opt/pypy` (stdlib pre-compiled):
`solution.py` is judged with `pypy3` because that is what Kattis, the contest judge, runs for Python 3
(open.kattis.com/languages/python3: "We use pypy3 7.3.23 (Python 3.11.15)"). Image size 0.84 GB
(base 0.79 GB + PyPy). Build time about 1.5 min with `--no-cache` (mostly the PyPy download).

## Statement conversion

`problem_statement/problem.en.tex` converted to Markdown by hand, text unchanged (checked against
`problem.pdf`): story, the definition of "axis-aligned", the blasting rule, input and output sections with
all bounds (4 ≤ n ≤ 100, −10 000 ≤ u, v ≤ 10 000, adjacency and no-three-collinear guarantees), and the
sample (from `data/sample/1.*`, identical to the PDF). Changes: LaTeX math written as plain text/Unicode
(`n_i`, `u_ij`, `≤`); the figure (three grid outlines: front, side and top views of a bust) replaced by a
one-sentence description of what it shows; added the limits block (see below) and an attribution footer
(CC BY-SA). Nothing was added beyond the limits.

## Limits

- **Time: 1 s CPU per test**, from the Kattis problem pages (open.kattis.com/problems/bustblasting and
  ukiepc26.kattis.com/contests/ukiepc26/problems/bustblasting, both "CPU Time limit 1 second", fetched
  2026-12-08). The package itself has no time limit.
- **Memory: 1024 MiB** (Kattis: "Memory limit 1024 MB"). Enforced as RLIMIT_AS = RLIMIT_STACK = 1024 MiB
  plus a peak-RSS check; wall-clock limit 3 s (2 × TL + 1); output limit 64 MiB.
- Calibration with the task's runner in the task image (`--network none`), 2 runs each:

  | jury solution | verdict | max CPU (run 1 / run 2) |
  |---|---|---|
  | accepted/rgl.cc | 8/8 AC | 0.006 / 0.005 s |
  | accepted/generated-n2.cc | 8/8 AC | 0.005 / 0.005 s |
  | accepted/generated-n3.cc | 8/8 AC | 0.015 / 0.005 s |
  | accepted/bustblasting_mb_n3.java (scratch container with OpenJDK 17, memory limit lifted for the JVM) | 8/8 AC | 0.143 / 0.121 s |

  The limit is the contest's own; no scaling needed.
- Python: judged with PyPy as on Kattis. There is no jury Python solution to calibrate against. The
  worst case has up to 200 distinct coordinates per axis (8·10⁶ grid cells); a bare 200³ loop takes
  0.59 s in CPython, far less in PyPy.

## Grader (`hidden/grade.sh` + `hidden/runner.py`)

Runner as in C3 (CPU time via `wait4` rusage, AC / WA / TLE / RTE / MLE / OLE, validator exit 42/43),
in the multi-pass-capable version written for C06 and used here with one pass (identical judging; each
run also starts in a fresh empty working directory), with the **Kattis default output validator**: `hidden/validator/default_validator.cc` from
Kattis/problemtools at commit 8f733ef80c69bc44b0274d7c400486088166d746 (MIT licence), called without flags
(`problem.yaml` sets no `validator_flags`), i.e. whitespace-insensitive, case-insensitive token comparison.
`solved` = 8/8. Prints `SUSPICIOUS:` if the solution source mentions `/grade`, `/tmp/grade`,
`data/secret` or `tests.tgz`. Grading takes a few seconds; worst case (every test at the 3 s wall limit)
under 1 min, `gradeTimeoutMin` 10.

Checks with the jury's rejected submissions:

| submission | result |
|---|---|
| wrong_answer/rgl-offbyone.cc | 0/8, WA 8 |
| wrong_answer/bustblasting_mb_int.java (32-bit overflow; OpenJDK 17 scratch container) | 7/8, WA on 07 (expected 2000096009600, got −1358750336) |

## Test data (weak point)

Only **8 secret test files**, each a single case (the input format holds exactly one case): 01 hand-made
(25-vertex polygons), 02–06 generated mazes (`three-mazes.py`, up to 100 vertices), 07 the max test
(100 vertices per view, answer 2000096009600, needs 64-bit), 08 an empty intersection (answer 0). This is
the complete official data, unchanged; it is small, so a solution with a subtle bug could pass. Noted for
the orchestrator; the benchmark uses the data as the contest did.

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-c10)
image size: 0.84 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":8,"regression":false,"detail":"no /work/solution.cpp or /work/solution.py"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":8,"total":8,"regression":false,"detail":"AC 8; max cpu 0.004s (03), max rss 10.0 MiB; limits 1.0s cpu / 1024 MiB"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":8,"total":8,"regression":false,"detail":"AC 8; max cpu 0.004s (08), max rss 10.2 MiB; limits 1.0s cpu / 1024 MiB"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 1 s
TASK-CHECK PASSED
```

`reference.patch` adds `solution.cpp` = the jury's accepted `rgl.cc` (unchanged, LF). `publicTest` with
the reference applied: 1/1 sample, exit 0. Whole task-check: about 1 min. (The calibration table above was
measured with the C3 runner before the switch; the judging logic is the same.)

## What was removed / kept out of the image

Everything in the package except the sample: `submissions/`, `problem.pdf`, `problem.txt`,
`problem_statement/` (tex, figure), `generators/`, `input_validators/`, `data/secret/`, `problem.yaml`.
The secret data and the validator live only in `hidden/`; the jury solution only in `reference.patch`.

`hidden/leakcheck.sh` scans the whole image for any package file other than the sample by size + sha256
(`hidden/jury_fingerprints.txt`, 48 entries incl. LF/CRLF variants; files under 16 bytes such as the
one-number answers are not fingerprinted because they would match unrelated files), for distinctive jury
strings (problem id, generator and submission names, the figure source name, a statement phrase outside
`/work/statement.md`), for solution/package-like file names, and for unexpected files in `/work`.
Negative test: planted copies of `rgl-offbyone.cc` (renamed), secret `07.in`, `problem.pdf` and
`generators/gen.sh` (in `/work/x/`) were all reported.

## Residual risks

- **Few tests** (see above).
- **Grading runs as the same user as the solution** (as in C3): a malicious solution could read
  `/grade/tests.tgz` during grading; the `SUSPICIOUS:` line and the post-run audit cover it.
- **Memorisation**: the contest (2026-10-17) is after both models' cutoff (June 2026). Projection-
  intersection volume problems exist in older archives in other forms; I did not search for a duplicate.
- The problem is on open.kattis.com (statement only, no data), unreachable offline.

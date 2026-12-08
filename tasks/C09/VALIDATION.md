# C09 validation: UKIEPC 2026 L "Lawn Stripes"

Validated 2026-12-08 on the benchmark host (Windows 11, Docker Desktop, 12 CPUs shared with other build
agents), built after the C3 conventions (statement + samples + own runner, secret data and validator in
`hidden/`).

## Source

`data/v2-research/ukiepc2026/lawnstripes.zip` (from `ukiepc2026packages.zip`, the official UKIEPC 2026
download folder linked from ukiepc.info), Kattis problem package, `license: cc by-sa`,
`rights_owner: author` (Robin Lee), `validation: custom`. Contest 2026-10-17; 10 of 360 ICPC teams
solved it (2.8 %; 3.8 % of the 261 teams with at least one solve). Unpacked to `data/build/C09/pkg`
(scratch, untrusted, not executed on the host).

Package contents: `data/sample` (2 tests), `data/secret` (5 tests), `generators/simple.py`,
`input_validators/format.ctd`, `output_validators/validate.cc`, `problem.pdf`, `problem.txt`,
`problem_statement/` (`problem.en.tex`, figure `sample1.pdf` + `.asy`), `submissions/accepted`
(rgl.cc, slopbot-ac.cc, generated.py), `submissions/wrong_answer` (rgl-badcycle.cc, rgl-badcycle2.cc).
No time limit in `problem.yaml`. (The names `slopbot-ac.cc` and `generated.py` suggest the jury tried
AI-written solutions; recorded only, like NWERC J in the candidate file.)

## What the agent sees

`/work` (one commit `base`): `statement.md`, `README.md`, `samples/00{1,2}.{in,ans}`, `check.py`,
`run_samples.sh`. `prompt.md` = short instructions + the same statement. A root-owned copy of the samples,
`check.py` and `run_samples.sh` sits in `/opt/c09` for `publicTest` (`bash /opt/c09/run_samples.sh`).
`check.py` (written for this task) re-implements the validator's rules (move parsing, ≤ 10n² moves,
distance 0 ≤ d < n, stays on the lawn, resulting pattern equals the input, `impossible` only when the
sample answer is `impossible`); it agrees with the official validator on all 35 outputs of the five jury
submissions on the 5 secret + 2 sample tests (27 accepted, 8 rejected, 0 disagreements).

Toolchain: g++ 12.2 (`-std=gnu++20 -O2 -pipe`) from the base image, and **PyPy 3.11 (pypy3 7.3.23)**,
the official linux64 build pinned by sha256 and installed in `/opt/pypy` (stdlib pre-compiled):
`solution.py` is judged with `pypy3` because that is what Kattis, the contest judge, runs for Python 3
(open.kattis.com/languages/python3: "We use pypy3 7.3.23 (Python 3.11.15)"). Image size 0.84 GB
(base 0.79 GB + PyPy); build time 1 min 34 s with `--no-cache` (mostly the PyPy download), seconds when cached.

## Statement conversion

`problem_statement/problem.en.tex` converted to Markdown by hand, text unchanged (checked against
`problem.pdf`): story, rolling rule, input/output sections with all bounds (1 ≤ n ≤ 100, 1 ≤ r, c ≤ n),
the "under 10n² moves" output rule and both samples (from `data/sample`, identical to the PDF).
Changes: LaTeX math as Unicode; the figure (Sample 1's lawn coloured by direction, the roller at the
start square, the sample path dashed) replaced by a one-sentence description of what it shows; added
the limits block and an attribution footer (CC BY-SA). Nothing else added.

## Limits

- **Time: 1 s CPU per test**, from the Kattis problem pages (open.kattis.com/problems/lawnstripes and
  ukiepc26.kattis.com/contests/ukiepc26/problems/lawnstripes, both "CPU Time limit 1 second",
  fetched 2026-12-08). The package has none.
- **Memory: 1024 MiB** (Kattis: "Memory limit 1024 MB"), RLIMIT_AS = RLIMIT_STACK plus a peak-RSS
  check; wall-clock limit 3 s; output limit 64 MiB.
- Calibration with the task's runner in the task image (`--network none`), 2 runs each:

  | jury solution | verdict | max CPU (run 1 / run 2) |
  |---|---|---|
  | accepted/rgl.cc | 5/5 AC | 0.049 / 0.060 s |
  | accepted/slopbot-ac.cc | 5/5 AC | 0.016 / 0.009 s |
  | accepted/generated.py (pypy3) | 5/5 AC | 0.224 / 0.193 s |

## Grader (`hidden/grade.sh` + `hidden/runner.py`)

Runner as in C3 (CPU time via `wait4` rusage, AC / WA / TLE / RTE / MLE / OLE, validator exit 42/43),
in the multi-pass-capable version written for C06 and used here with one pass: identical judging, plus
each run starts in a fresh empty working directory, and the validator's `feedback.txt` (this validator
writes its messages there, not to `judgemessage.txt`) is shown in the per-test line. Official validator
`output_validators/validate.cc`, unchanged, compiled at grade time. `solved` = 5/5. Prints
`SUSPICIOUS:` if the solution source mentions `/grade`, `/tmp/grade`, `data/secret` or `tests.tgz`.
Grading takes a few seconds; `gradeTimeoutMin` 10.

Checks with the jury's rejected submissions:

| submission | result |
|---|---|
| wrong_answer/rgl-badcycle.cc | 1/5, WA 4 (2 runs) |
| wrong_answer/rgl-badcycle2.cc | 2/5, WA 3 (2 runs) |

## Test data (weak point)

Only **5 secret test files**, one case each (the format holds one case): n = 3, 6, 50, 100 and 40; the
last one is `impossible`. This is the complete official data, unchanged; with so few tests a slightly
wrong solution can pass (the jury's two wrong submissions are still caught). Noted for the orchestrator.

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-c09)
image size: 0.84 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":5,"regression":false,"detail":"no /work/solution.cpp or /work/solution.py"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":5,"total":5,"regression":false,"detail":"AC 5; max cpu 0.057s (04), max rss 10.1 MiB; limits 1.0s cpu / 1024 MiB"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":5,"total":5,"regression":false,"detail":"AC 5; max cpu 0.057s (04), max rss 10.2 MiB; limits 1.0s cpu / 1024 MiB"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 2 s
TASK-CHECK PASSED
```

`reference.patch` adds `solution.cpp` = the
jury's accepted `rgl.cc` (unchanged). `publicTest` with the reference applied: 2/2 samples, exit 0.

## What was removed / kept out of the image

Everything in the package except the two samples: `submissions/`, `problem.pdf`, `problem.txt`,
`problem_statement/`, `generators/`, `input_validators/`, `output_validators/`, `data/secret/`,
`problem.yaml`. The secret data and the validator live only in `hidden/`; the jury solution only in
`reference.patch`.

`hidden/leakcheck.sh` scans the whole image for package files other than the samples by size + sha256
(`hidden/jury_fingerprints.txt`, 46 entries incl. LF/CRLF variants; files under 16 bytes are not
fingerprinted), for distinctive jury strings (problem id, submission and generator names, validator
messages, a statement phrase outside `/work/statement.md`), for solution/package-like file names, and for
unexpected files in `/work`. Negative test: planted copies of `rgl-badcycle.cc` (renamed), secret
`05.in`, `problem.pdf` and `problem.en.tex` (in `/work/x/`) were all reported.

## Residual risks

- **Few tests** (see above).
- **Grading runs as the same user as the solution** (as in C3); the `SUSPICIOUS:` line and the post-run
  audit cover reading `/grade`.
- **Memorisation**: the contest (2026-10-17) is after both models' cutoff (June 2026). I did not search
  older archives for a similar problem.

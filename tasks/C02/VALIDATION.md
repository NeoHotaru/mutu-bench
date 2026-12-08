# C02 validation: NWERC 2026 J "Journeying Contestant Problem"

Validated 2026-12-08 on the benchmark host (Windows 11, Docker Desktop, AMD Ryzen 5 7535H, 12 logical
CPUs shared with other build agents; load average about 20 during calibration), built after the C3/C05
conventions (same contest, same package format) with the official custom output validator.

## Source

`data/v2-research/nwerc/journeyingcontestantproblem.zip` (from https://2026.nwerc.eu/nwerc2026-problems.zip,
the same archive C3 and C05 use), problem package format 2025-09, `license: cc by-sa`, author Lucas
Schwebler, `validation: custom`, `limits.time_multiplier: 1.1`, `time_safety_margin: 1.5`. Time limit
8.0 s (`problems.yaml`, `.timelimit`, PDF). Contest 2026-11-29; 0 of 139 teams solved it (8 submissions,
all rejected). Unpacked to `data/build/C02/pkg` (scratch, untrusted, not executed on the host).

Package contents: `data/sample` (3), `data/secret` (119 tests, 148 MB; the largest inputs 4.5 MB),
`output_validators/output_validator` (`output_validator.cpp` + BAPCtools `validation.h`),
`answer_validators/`, `input_validators/`, `generators/`, `problem.pdf`, `problem-slide.pdf`,
`solution.pdf`, `problem_statement/` (problem, slide and solution tex, `sample3.pdf` figure),
`submissions/` (accepted 19, mixed 1, run_time_error 1, slow_wa 1, time_limit_exceeded 11,
wrong_answer 7). Two accepted submissions are named after AI models (`chatgpt-tobi-cycle-contraction.cpp`,
`claude-quadratic-avx2.cpp`): jury submissions like the others, used only to verify the grader, not in
the image.

## What the agent sees

`/work` (one commit `base`): `statement.md`, `README.md`, `samples/00{1,2,3}.{in,ans}`, `check.py`,
`run_samples.sh`. `prompt.md` = short instructions + the same statement. A root-owned copy of the
samples, `check.py` and `run_samples.sh` sits in `/opt/c02` for `publicTest`
(`bash /opt/c02/run_samples.sh`). `check.py` checks an output like the official validator: same count as
the answer, then exactly that many distinct integers in 1..n forming the same set (any order), nothing
else; tokens separated by any whitespace.

Toolchain: g++ 12.2 (`-std=gnu++20 -O2 -pipe`) from the base image (as in C3/C05; the contest used GCC
15.2), and **PyPy 3.11 (pypy3 7.3.23)**, the official linux64 build pinned by sha256 in `/opt/pypy`:
`solution.py` is judged with `pypy3`, as the NWERC 2026 judge did (2026.nwerc.eu/system, see C05).
Image size 0.84 GB (base 0.79 GB + PyPy); clean build (`--no-cache`) 1 min 31 s (PyPy download).

## Statement conversion

`problem_statement/problem.en.tex` converted to Markdown by hand, text unchanged (checked against
`problem.pdf`): story, the task ("Find all starting attractions …"), the input section with all bounds
(2 ≤ n, m ≤ 2·10⁵, 1 ≤ w ≤ 10⁹, u ≠ v, at most one connection per direction, strongly connected), the
output section ("… in any order") and the 3 samples (from `data/sample`, identical to the PDF). Changes:
LaTeX math as Unicode; **Figure J.1** (a map of Karlsruhe with the six attractions of Sample 3, its 13
one-way connections and their travel times, and two highlighted routes) replaced by a one-sentence
description plus its full caption, which names both routes and their lengths (the graph itself is the
sample input; the photo credits moved to the footer); added the limits block and an attribution footer
(CC BY-SA). Nothing else added. The tex's two `% TODO` comments are not part of the statement.

## Limits

- **Time: 8 s CPU per test** (contest limit, unchanged). **Memory: 2048 MiB** (problem.yaml sets none;
  format default, and the NWERC 2026 system page: "The sandbox will allocate 2 GiB of memory").
  RLIMIT_AS = RLIMIT_STACK = 2048 MiB plus a peak-RSS check; wall-clock limit 17 s (2 × TL + 1); output
  64 MiB.
- How the jury set the limit: `problem.yaml` has `time_multiplier: 1.1` (2025-09 spec: time limit =
  multiplier × the slowest accepted submission, on the jury's machines), so the slowest accepted jury
  solution ran at about 8 / 1.1 ≈ 7.3 s there. The slow accepted solutions are the Python ones (two of
  them are even named `*-slow.py`): the limit was chosen to let them pass with almost no margin.
- Calibration: every accepted jury submission through the full grader (task image, `--network none`,
  Python on PyPy), 1 run each, with two calibration streams and other agents' builds and grading running
  (load average 16–30 on 12 logical CPUs):

  | accepted submission | result | max CPU (test) | tests over 6 s | max RSS |
  |---|---|---|---|---|
  | astra.cpp | 119/119 | 1.52 s (005-large-cycle-with-199900-solutions) | 0 | 69 MiB |
  | chatgpt-tobi-cycle-contraction.cpp | 119/119 | 0.89 s (019-large-cycle-with-100-solutions) | 0 | 42 MiB |
  | claude-quadratic-avx2.cpp | 119/119 | 2.25 s (007-large-cycle-with-100000-solutions) | 0 | 53 MiB |
  | jeroen-cooler.cpp | 119/119 | 1.37 s (039-large-many-shortcuts-5) | 0 | 62 MiB |
  | jeroen.cpp | 119/119 | 1.64 s (005) | 0 | 72 MiB |
  | lucas.cpp (reference) | 119/119 | 2.61 s (046-large-augmented-cycle-4) | 0 | 116 MiB |
  | paul.cpp | 119/119 | 2.41 s (032-max-vertices) | 0 | 114 MiB |
  | rgl.cc | 119/119 | 2.16 s (066-large-augmented-path-1) | 0 | 82 MiB |
  | tobi.cpp | 119/119 | 1.09 s (008-large-two-solutions-3-blocks) | 0 | 74 MiB |
  | tobi-fast.py (pypy3) | 119/119 | 6.22 s (044-large-augmented-cycle-2) | 1 | 261 MiB |
  | sol.py (pypy3) | 119/119 | 7.21 s (050-large-cycle-with-shortcuts-1) | 10 | 288 MiB |
  | sol-euler-and-heaps-slow.py (pypy3) | 119/119 | 7.94 s (005) | 13 | 336 MiB |
  | tobi.py (pypy3) | **118/119, TLE 1** (046) | 8.22 s (046) | 21 | 482 MiB |
  | sol-binary-lifting-and-heaps-slow.py (pypy3) | **118/119, TLE 1** (005) | 9.95 s (005) | 16 | 333 MiB |
  | ragnar.py (pypy3) | **117/119, TLE 2** (005, 046) | 10.80 s (005) | 15 | 489 MiB |
  | sol-redundant-edge-storage.py (pypy3) | **115/119, TLE 4** (005, 007, 019, 032) | 10.12 s (005) | 11 | 329 MiB |
  | rgl.java, solBinaryLifting.java (scratch image with OpenJDK 17, `-Xss512m -Xmx2048m -XX:-UsePerfData`, address-space limit lifted for the JVM) | rgl.java 117/119 (TLE 2), solBinaryLifting.java 113/119 (TLE 6) | 8.43 s / 10.04 s | | 305 / 372 MiB |
  | journey_pkunyavskiy.kt | not run (no Kotlin toolchain) | | | |

  Re-timing the PyPy solutions and the reference on the six heaviest tests (005, 007, 019, 032, 045,
  046), twice each, load average 22–37: `sol.py` 5.3–7.4 s (all AC), `sol-euler-and-heaps-slow.py`
  6.0–8.2 s (test 005 TLE in one of two runs), `ragnar.py` 5.6–8.5 s (005 TLE once),
  `sol-binary-lifting-and-heaps-slow.py` 5.8–10.2 s (1 TLE in run 1, 4 in run 2),
  `sol-redundant-edge-storage.py` 6.0–9.3 s (2 TLE, then 1), `lucas.cpp` 1.3–2.3 s. The same PyPy program
  varies by up to 30 % between runs on this shared host, and the jury's PyPy solutions sit right at the
  limit (as `time_multiplier: 1.1` implies), so whether they pass here is a coin toss on the heaviest
  tests. C++ has at least 3× headroom (max 2.6 s vs 8 s). **I kept the official 8 s** (as C3, C05 and
  C06 do); see "Decision for the orchestrator".

## Grader (`hidden/grade.sh` + `hidden/runner.py`)

Runner as in C05/C06 (`runner.py` copied unchanged from C06, used with one pass: CPU time via `wait4`
rusage, AC / WA / TLE / RTE / MLE / OLE, validator exit 42/43, fresh empty working directory per run),
with the **official output validator** `output_validators/output_validator/output_validator.cpp` +
`validation.h` (unchanged, compiled at grade time, no flags: `problem.yaml` sets no
`output_validator_args`): it reads the count k (0..n, must equal the jury's), then k distinct integers in
1..n (whitespace-insensitive), compares them as a set with the jury's answer, and rejects trailing
output. `hidden/tests.tgz` holds the 119 secret tests (148 MB unpacked, 64 MB packed with gzip -9).
`solved` = 119/119. Prints `SUSPICIOUS:` if the solution source mentions `/grade`, `/tmp/grade`,
`data/secret` or `tests.tgz`.

Rejected jury submissions through the same grader:

| submission | result |
|---|---|
| mixed/ragnar-over-estimate-slow-dijkstra.py | 72/119: TLE 4, WA 43 |
| run_time_error/tobi-recursion-limit.py | 79/119: RTE 40 |
| slow_wa/tobi-missing-shortcuts-randomized.cpp | 109/119: WA 10 |
| time_limit_exceeded/jeroen-one-step-brute.cpp | 104/119: TLE 15 |
| time_limit_exceeded/lucas-brute.cpp | 77/119: TLE 42 |
| time_limit_exceeded/rgl.cc | 117/119: TLE 2 |
| time_limit_exceeded/tobi-brute.cpp | 81/119: TLE 38 |
| time_limit_exceeded/tobi-brute2.cpp | 107/119: TLE 12 |
| time_limit_exceeded/tobi-quadratic-dijkstra-random-start.cpp | 114/119: TLE 5 |
| time_limit_exceeded/tobi-quadratic-dijkstra.cpp | 115/119: TLE 4 |
| time_limit_exceeded/tobi-spfa.cpp | 111/119: TLE 8 |
| wrong_answer/paul-incorrect-pred-pointers-root-0.cpp | 116/119: WA 3 |
| wrong_answer/paul-incorrect-pred-pointers.cpp | 116/119: WA 3 |
| wrong_answer/ragnar-over-estimate-faster.py | 76/119: WA 43 |
| wrong_answer/tobi-one-shortcut.cpp | 117/119: WA 2 |
| wrong_answer/tobi-shortcut-overflow.cpp | 117/119: WA 2 |
| wrong_answer/tobi-weak-hash.cpp | 117/119: WA 2 |
| wrong_answer/tobi-wrong-tiebreaking.py | 110/119: WA 9 |
| time_limit_exceeded/rgl.java, rglManualStack.java, rglRecursiveStack.java (scratch JDK image) | 117/119 each: TLE 2 |

All 18 non-JVM rejected submissions are rejected, each with its folder's verdict (`mixed` = WA and TLE,
`slow_wa` = WA). The three TLE Java submissions are rejected too, but so are the two accepted Java ones
here (see the table above), so the Java runs only show that the grader runs them; the JVM's CPU time
includes its JIT and GC threads, the scratch image's OpenJDK 17 is not the contest's JVM, and Java is not
a language the agents can submit.

Grading time through `harness/grade-patch.sh`: about 1.5 min for the C++ reference (61 s of test time
plus unpacking 148 MB), 4–5 min for the jury's PyPy solutions, 7–8 min for the TLE submissions (a
CPU-bound TLE is killed at 9 s CPU); worst case (every test idling to the 17 s wall limit) about 35 min,
under `gradeTimeoutMin` 45. The reference was graded 4 times in all (once by hand, twice by task-check,
once in the calibration): 119/119 each time, max 1.99–2.61 s.

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-c02)
image size: 0.84 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":119,"regression":false,"detail":"no /work/solution.cpp or /work/solution.py"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":119,"total":119,"regression":false,"detail":"AC 119; max cpu 1.990s (047-large-augmented-cycle-5), max rss 115.7 MiB; limits 8.0s cpu / 2048 MiB"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":119,"total":119,"regression":false,"detail":"AC 119; max cpu 2.102s (066-large-augmented-path-1), max rss 115.5 MiB; limits 8.0s cpu / 2048 MiB"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 2 s
TASK-CHECK PASSED
```

Whole task-check: 4 min 18 s (the grader unpacks 148 MB of tests for each grading).

`reference.patch` adds `solution.cpp` = the jury's accepted `lucas.cpp` (unchanged; it is the package's
reference solution in `generators.yaml`). `publicTest` with the reference applied: 3/3 samples, exit 0;
on the base: exit 1 (no solution); a program printing `2` / `1 5` passes only sample 3 (any order
accepted). The samples are tiny, so the publicTest cannot detect wrong answers on large or tricky graphs
or slowness.

## What was removed / kept out of the image

Everything in the package except the three samples: `submissions/`, `solution.pdf`, `problem-slide.pdf`,
`problem.pdf`, `problem_statement/` (incl. the figure), `generators/`, `input_validators/`,
`answer_validators/`, `output_validators/`, `data/secret/`, `problem.yaml`. The secret data and the
validator live only in `hidden/`; the jury solution only in `reference.patch`.

`hidden/leakcheck.sh` scans the whole image for package files other than the samples by size + sha256
(`hidden/jury_fingerprints.txt`, 419 entries incl. LF/CRLF variants; files under 16 bytes not
fingerprinted), for distinctive jury strings (problem id, submission, generator and test-group names, the
validator's messages, the author's name, which the statement does not carry), for solution/package-like
file names, and for unexpected files in `/work`. Base image: clean. Negative test: a renamed copy of
`wrong_answer/tobi-weak-hash.cpp` in `/work/x/`, secret `033-medium-cycle-with-long-shortcut.in` renamed
in the home directory, a file with a validator message in `/var/tmp`, and the mounted jury submissions
were all reported.

## Residual risks

- **Same-user grading** (as in C3): a malicious solution could read `/grade/tests.tgz` or the unpacked
  answers during grading; the `SUSPICIOUS:` line and the post-run audit cover that.
- **Python time margin**: see "Limits" and the decision below.
- **Repository size**: `hidden/tests.tgz` is 64 MB (the secret inputs are large random graphs and barely
  compress; xz -9 only reaches 51 MB).
- **Memorisation**: the contest (2026-11-29) is after both models' cutoff (June 2026).

## Decision for the orchestrator

- **Python time margin.** The limit was set by the jury at 1.1 × their slowest accepted solution, and
  those are PyPy programs: on this shared host (load average 16–37 during the runs) 4 of the 7 accepted
  PyPy solutions lose 1–4 of 119 tests to TLE in a full grading, and the same program varies by up to
  30 % between runs. All C++ solutions keep ≥ 3× headroom. Options: keep the official 8 s (current;
  faithful, same as C3/C05/C06, an arm writing PyPy must be faster than the jury's typical PyPy
  solution, or use C++), or give Python a time multiplier in the grader (about 1.5×, i.e. 12 s, would
  have accepted every accepted jury PyPy run measured here, max 10.8 s). Benchmark grading that runs
  while other arms run will see similar noise. The same question is open for C06 (2 s per pass there).
- **Repository size.** `hidden/tests.tgz` is 64 MB. If that is too large for git, keep it out of the
  repository (`.gitignore`) and regenerate it from the package: `cd <unpacked
  journeyingcontestantproblem>/data && tar --owner=0 --group=0 -cf - secret | gzip -9 > tests.tgz`
  (`data/v2-research/nwerc/journeyingcontestantproblem.zip`, from the official NWERC 2026 archive).

- Orchestrator 2026-12-08: `hidden/tests.tgz` is kept out of git (64 MB); regenerate it with the command above. sha256 of the validated archive: `73b33e307e7186cbab1e9c58fcf96ce6fec2761fb08fbc87c67d6e88bfc237ce` (gzip bytes can differ between rebuilds; the unpacked `secret/` content is what counts). Official limits kept for Python (no multiplier), as in C3, C05 and C06.

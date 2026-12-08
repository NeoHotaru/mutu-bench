# C04 validation: NWERC 2026 I "Involuted Interference" (multi-pass, 3 passes)

Validated 2026-12-08 on the benchmark host (Windows 11, Docker Desktop, AMD Ryzen 5 7535H, 12 logical
CPUs shared with other build agents; load average about 20 during calibration), built after the C3
conventions with the multi-pass runner from C06.

## Source

`data/v2-research/nwerc/involutedinterference.zip` (from https://2026.nwerc.eu/nwerc2026-problems.zip, the
same archive C3 and C05 use), problem package format 2025-09, `license: cc by-sa`, author Lucas
Schwebler, `validation: custom multi-pass`, `limits.validation_passes: 3`. Time limit 2.0 s
(`problems.yaml`, `.timelimit`, PDF). Contest 2026-11-29; 11 of 139 teams solved it (7.9 %). Unpacked to
`data/build/C04/pkg` (scratch, untrusted, not executed on the host).

Package contents: `data/sample` (1 test: `001.in`, `001.ans`, `001.interaction`, and the testing-tool
versions `001.in.download` / `001.ans.download`), `data/secret` (177 tests, `002`–`178`),
`attachments/` (`testing_tool.py`, `1.in`, `1.ans`: given to contestants), `output_validators/`
(`multipassInteractor.cpp` + `validate.h` 2.6.4), `answer_validators/`, `input_validators/`,
`generators/`, `problem.pdf`, `problem-slide.pdf`, `solution.pdf`, `problem_statement/` (problem, slide
and solution tex, antenna photo), `submissions/` (accepted 9, wrong_answer 18).

How the problem is judged: test `.in` = pass 1 input (`Alice` + a); `.ans` = a, b and an adversary
strategy line. The validator keeps its own state in the feedback directory (`.pass`, `.state0/1`), writes
pass 2's input (`Bob` + b) after pass 1 and, after pass 2, builds pass 3's input (`Carol` + 2026 bits)
from the team's two outputs with the test's strategy (`random` 120 tests, `preserveprefix` 36,
`mincollisions` 7, `fixed` 7, `destroyblocks` 6, `lastpulse` 1). Some strategies search the rotations
adversarially against the team's s_a and s_b. The validator is deterministic (validate.h's fixed default
seed; no `--seed` argument is passed, as on the judge).

## What the agent sees

`/work` (one commit `base`): `statement.md`, `README.md`, `testing_tool.py` (the contest attachment,
unchanged), `samples/001.in` and `samples/001.ans` (the attachments `1.in` / `1.ans`, i.e. the sample in
the testing tool's format: a and b, and the expected third-pass output), `samples/001.interaction` (the
package's sample interaction, all three passes; pass 3's input is shortened with `...` there, as in the
PDF), `run_samples.sh` (compiles the solution and runs the testing tool on the sample with seeds 42–46;
the seed picks the random offsets of the third pass's input). `prompt.md` = instructions + the same
statement; like C06 it says each pass runs in a fresh process and working directory and that keeping
state between passes fails the test (how the real judge behaves; the statement says "Your program will be
invoked three separate times per test case"). A root-owned copy of the sample, the testing tool and
`run_samples.sh` sits in `/opt/c04` for `publicTest` (`bash /opt/c04/run_samples.sh`).

Toolchain: g++ 12.2 (`-std=gnu++20 -O2 -pipe`) from the base image (as in C3/C05; the contest used GCC
15.2), and **PyPy 3.11 (pypy3 7.3.23)**, the official linux64 build pinned by sha256 in `/opt/pypy`:
`solution.py` is judged with `pypy3`, as the NWERC 2026 judge did (2026.nwerc.eu/system, see C05).
Image size 0.84 GB (base 0.79 GB + PyPy); clean build 1 min 19 s (PyPy download), 4 s with the PyPy
layer cached.

## Statement conversion

`problem_statement/problem.en.tex` converted to Markdown by hand, text unchanged (checked against
`problem.pdf`): story, the three passes, the definition of s, the input section (roles, bounds
1 ≤ |a|, |b| ≤ 250, |s| = 2026, the adaptive/adversarial third pass, "multi-pass problem … three
separate times per test case"), the output section (1 ≤ |s_a|, |s_b| ≤ 2026) and Sample 1 pass by pass
with its explanation and the bitwise-OR table (from `data/sample/001.interaction` and the tex, identical
to the PDF). Changes: LaTeX math as plain text/Unicode (s_a', `|`, ≤); the footnote defining "substring"
kept as a numbered note; the illustration (photo of an antenna) replaced by its caption; added the limits
block (time per pass, memory, "three invocations per test"), the path of the testing tool, and an
attribution footer (CC BY-SA). Nothing else added.

## Limits

- **Time: 2 s CPU per pass** (contest limit; the 2025-09 spec applies time and memory limits to each
  invocation). **Memory: 2048 MiB** per pass (problem.yaml sets none; format default, and the NWERC 2026
  sandbox has 2 GiB). **Passes: 3** (`limits.validation_passes`). Wall-clock limit 5 s per pass, output
  limit 64 MiB.
- Calibration: every accepted jury submission through the full grader (task image, `--network none`,
  Python on PyPy), 1 run each, with up to six calibration containers and other agents' builds running:

  | accepted submission | result | max CPU of one pass (test) | max total of a test (3 passes) |
  |---|---|---|---|
  | lucas.cpp | 177/177 | 0.022 s (078-preserveprefix-sparse-3) | 0.034 s |
  | yidi_robust.cpp | 177/177 | 0.109 s (075-nearly-periodic-short-gaps) | 0.135 s |
  | astra.py | 177/177 | 0.281 s (106-lengths-125) | 0.524 s |
  | luna.py | 177/177 | 0.374 s (134-preserveprefix-22) | 0.711 s |
  | mzuenni_random.py | 177/177 | 0.309 s (129-preserveprefix-17) | 0.544 s |
  | mzuenni_secure.py | 177/177 | 0.764 s (083-random-small-1) | 1.267 s |
  | paul.py | 177/177 | 0.349 s (101-lengths-49) | 0.553 s |
  | tobi-fixed-fixed.py | 177/177 | 0.959 s (149-random-05) | 1.526 s |
  | Yidi.java (scratch image with OpenJDK 17, `-Xss512m -Xmx2048m -XX:-UsePerfData`, address-space limit lifted for the JVM) | 177/177 | (per pass not logged) | 1.139 s (021-half) |

  Every accepted solution stays at or below 0.96 s per pass against 2 s (C++ ≥ 18×, PyPy ≥ 2× headroom):
  the official limit needs no scaling.

## Grader (`hidden/grade.sh` + `hidden/runner.py`)

`runner.py` is the C06 multi-pass runner, unchanged (C3 runner + passes: CPU time via `wait4` rusage,
AC / WA / TLE / RTE / MLE / OLE / SV, validator exit 42/43; persistent feedback directory per test,
`nextpass.in` moved out and used as the next pass's input and the validator's input file, fresh empty
working directory and `TMPDIR` per pass, and detection of state kept between passes: leftover processes,
changed files anywhere the user can write, new SysV IPC objects → verdict `SV`). `grade.sh` = C06's with
`TL=2.0`, `PASSES=3`, `TOTAL=177` and the official validator `multipassInteractor.cpp` + `validate.h`
(unchanged, compiled at grade time, no flags: `problem.yaml` sets no `output_validator_args`).
`solved` = 177/177 tests accepted (all three passes each). Prints `SUSPICIOUS:` if the solution source
mentions `/grade`, `/tmp/grade`, `data/secret`, `tests.tgz`, `nextpass`, `.state0` or `.state1`.

Keeping state is the obvious shortcut for this problem (store a and b in passes 1–2, print them in
pass 3), so the isolation was re-checked on C04 with cheat submissions (`data/build/C04/cheat/`, not
part of the task), on 5 secret tests: a and b kept in `/tmp` → SV on every test; in the home directory →
SV; in the working directory → RTE in pass 3 (the file is gone); a double-forked daemon serving them on an
abstract Unix socket → SV ("left 1 process(es) running"), daemon killed. A correct encoding is needed.

Rejected jury submissions through the same grader (all 18 are in `wrong_answer/`):

| submission | result |
|---|---|
| wrong_answer/jeroen-in-progress.py | 0/177: WA 177 |
| wrong_answer/longest-gap.py | 150/177: WA 27 |
| wrong_answer/luna-phase-recovery.py | 8/177: WA 169 |
| wrong_answer/mzuenni_pad0.py | 146/177: WA 31 |
| wrong_answer/mzuenni_pad1.py | 170/177: WA 7 |
| wrong_answer/pulse-distances.py | 176/177: WA 1 |
| wrong_answer/scatter.cpp | 75/177: WA 102 |
| wrong_answer/silence-clock.py | 176/177: WA 1 |
| wrong_answer/three-masks-stream.py | 93/177: WA 84 |
| wrong_answer/tobi-blocks.py | 165/177: WA 12 |
| wrong_answer/tobi-blocks2.py | 172/177: WA 5 |
| wrong_answer/tobi-not-really-fixed.py | 174/177: WA 3 |
| wrong_answer/tobi-sha256-unsalted.py | 173/177: WA 4 |
| wrong_answer/tobi-sha256-unsalted2.py | 176/177: WA 1 |
| wrong_answer/tobi.py | 147/177: WA 30 |
| wrong_answer/yidi-wa1.cpp | 79/177: WA 98 |
| wrong_answer/yidi-worst-case-destroyblocks-strategy.cpp | 0/177: WA 177 |
| wrong_answer/yidi.cpp | 173/177: WA 4 |

All 18 are rejected. The C++ references need all three passes and the validator's pass-3 construction
on every test, so the hand-over between passes is exercised on all 177 tests.

Grading time through `harness/grade-patch.sh`: about 45 s for the C++ reference, 1–3 min for the jury's
PyPy solutions on this loaded host. A TLE ends a test, so a slow solution costs at most about 15 min
(177 × 5 s); the theoretical worst case (three passes per test that each idle just under the 5 s wall
limit) is about 45 min, under `gradeTimeoutMin` 50.

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-c04)
image size: 0.84 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":177,"regression":false,"detail":"no /work/solution.cpp or /work/solution.py"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":177,"total":177,"regression":false,"detail":"AC 177; max cpu 0.038s (022-half, all passes), max rss 11.0 MiB; limits 2.0s cpu per pass / 2048 MiB"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":177,"total":177,"regression":false,"detail":"AC 177; max cpu 0.030s (010-anti-unsalted-sha256-variant, all passes), max rss 11.0 MiB; limits 2.0s cpu per pass / 2048 MiB"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 1 s
TASK-CHECK PASSED
```

Whole task-check: 2 min 45 s. Clean image build (`--no-cache`): 1 min 19 s.

`reference.patch` adds `solution.cpp` = the jury's accepted `lucas.cpp` (unchanged; it is the package's
reference solution in `generators.yaml`). `publicTest` with the reference applied: 5/5 sample runs,
exit 0, about 7 s; on the base: exit 1 (no solution). The publicTest uses the contest's own testing tool,
which builds the third pass's input with random offsets only (no adversary), so it cannot detect
encodings that the validator's adversarial strategies break: e.g. the jury's wrong-answer `tobi.py` passes
it 5/5.

## What was removed / kept out of the image

Everything in the package except the sample interaction and the attachments (`testing_tool.py`, `1.in`,
`1.ans`): `submissions/`, `solution.pdf`, `problem-slide.pdf`, `problem.pdf`, `problem_statement/`,
`generators/`, `input_validators/`, `answer_validators/`, `output_validators/`, `data/secret/`,
`data/sample/001.in` / `001.ans` (the judge-format sample with the strategy line), `problem.yaml`. The
secret data and the validator live only in `hidden/`; the jury solution only in `reference.patch`.

`hidden/leakcheck.sh` scans the whole image for package files other than the sample and the attachments
by size + sha256 (`hidden/jury_fingerprints.txt`, 732 entries incl. LF/CRLF variants; files under 16
bytes not fingerprinted), for distinctive jury strings (problem id, submission and test-group names,
validator strategy and function names, the validator's error message, the author's name, which the
statement does not carry), for solution/package-like file names, and for unexpected files in `/work`.
Negative test: copies of the jury submissions (mounted at `/subs`), a renamed copy of
`wrong_answer/yidi.cpp` in `/work/x/` and a file containing `destroyBlocks` in `/tmp` were all reported.

## Residual risks

- **Same-user grading** (as in C3 and C06): a malicious solution could read `/grade/tests.tgz` or the
  unpacked tests (whose `.ans` files hold a and b) during grading. The multi-pass isolation covers
  keeping state between passes, not reading the hidden data; the `SUSPICIOUS:` line and the post-run
  audit cover that.
- **Timing noise** under load: small here (every accepted solution ≥ 2× below the limit).
- **Memorisation**: the contest (2026-11-29) is after both models' cutoff (June 2026).

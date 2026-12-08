# C06 validation: BAPC 2026 B "Balloons and Dubloons" (multi-pass)

Validated 2026-12-08 on the benchmark host (Windows 11, Docker Desktop, 12 CPUs shared with other build
agents), built after the C3 conventions plus a multi-pass runner.

## Source

BAPC 2026 "All Data and Solutions" (https://chipcie.wisv.ch/archive/2026/bapc/solutions.zip), file
`data/v2-research/bapc2026/balloonsanddubloons.zip`: problem package format 2025-09, `type: multi-pass`,
`license: cc by-sa`, `rights_owner: The BAPC 2026 Jury`, credits Marijn Adriaanse,
`limits.time_limit: 2.0` (also in `problems.yaml`). Contest 2026-10-31: 0 of 51 student teams solved it
(1 of 5 company teams did). Unpacked to `data/build/C06/pkg` (scratch, untrusted, not executed on the
host).

Package contents: `data/sample` (2 tests with `.interaction` files), `data/secret` (200 tests),
`attachments/testing_tool.py` (given to contestants), `output_validator/` (`output_validator.cpp` +
BAPCtools `validation.h`), `answer_validators/`, `input_validators/`, `generators/`, `statement/`
(tex, PDF, illustration photo), `solution/` (solution sketch PDF/tex), `submissions/` (accepted 11,
mixed 2, rejected 1, run_time_error 2, time_limit_exceeded 1, wrong_answer 12).

## What the agent sees

`/work` (one commit `base`): `statement.md`, `README.md`, `samples/00{1,2}.in` and
`samples/00{1,2}.interaction` (both passes of each sample), `testing_tool.py` (the contest's attachment,
unchanged), `run_samples.sh` (compiles the solution and runs the testing tool on both samples).
`prompt.md` = instructions + the same statement; it says each pass runs in a fresh process and working
directory and that keeping state between passes fails the test (this is how the real judge behaves; the
statement only says "Your program will be invoked two times"). A root-owned copy of the samples, the
testing tool and `run_samples.sh` sits in `/opt/c06` for `publicTest` (`bash /opt/c06/run_samples.sh`).

Toolchain: g++ 12.2 (`-std=gnu++20 -O2 -pipe`) from the base image, and **PyPy 3.11 (pypy3 7.3.23)**,
the official linux64 build pinned by sha256 in `/opt/pypy` (stdlib pre-compiled). `solution.py` is judged
with `pypy3`: BAPC 2026's systems page lists "CPython 3 & PyPy 3 … PyPy for speed" (`mypython` runs PyPy),
and the jury's accepted Python solutions need it (under CPython 3.11, `hash_sol_cheese_3.py` and
`hash_sol_cheese_4.py` took up to 4.1 s for a test). Image size 0.84 GB (base 0.79 GB + PyPy); clean build
about 1.5 min (PyPy download).

## Statement conversion

`statement/problem.en.tex` converted to Markdown by hand, text unchanged (checked against
`problem.en.pdf`): story, the multi-pass input description with both roles, the guarantee n > k², the
matey input rule, the output rules, and both samples as pass-by-pass input/output (from
`data/sample/*.interaction`, identical to the PDF). Changes: the illustration (a photo of three pirates)
replaced by its caption; the struck-out "dubloon" written as `~~dubloon~~`; added the limits block
(time per pass, memory, "two invocations per test"), the path of the testing tool, and an attribution
footer (CC BY-SA). Nothing else added. The two commented-out alternative output formats in the tex were
not included (they are not part of the problem).

## Limits

- **Time: 2 s CPU per pass** (`limits.time_limit: 2.0`; the 2025-09 spec applies time and memory limits
  to each invocation separately). **Memory: 2048 MiB** per pass (format default; problem.yaml sets none).
  **Passes: 2** (`validation_passes` default). Wall-clock limit 5 s per pass, output limit 64 MiB.
- Calibration: every jury submission except the Kotlin one (no Kotlin toolchain in the image) through
  the full grader (task image, `--network none`, Python on PyPy), 1 run each, with three calibration
  containers and other agents' builds running at the same time:

  | submission (package folder) | result | max CPU of a test (both passes) |
  |---|---|---|
  | accepted/leon_a2.cpp | 200/200 AC | 0.056 s |
  | accepted/leon_s1.cpp | 200/200 AC | 0.040 s |
  | accepted/mike.cpp | 200/200 AC | 0.102 s |
  | accepted/marijn_fixed.py | 200/200 AC | 1.082 s |
  | accepted/marijn_golf.py | 200/200 AC | 1.369 s |
  | accepted/marijn_lowercase_x.py | 200/200 AC | 1.307 s |
  | accepted/marijn_random_whitespace.py | 200/200 AC | 1.198 s |
  | accepted/tobi-with-kleq4-hardcoded.py | 200/200 AC | 0.554 s |
  | accepted/hash_sol_cheese_3.py | **199/200, TLE 1** | 3.886 s |
  | accepted/hash_sol_cheese_4.py | **198/200, TLE 2** | 3.825 s |

  Re-timing on the six largest tests (011–016), twice, per pass: `marijn_golf.py` 0.35–0.68 s per pass;
  `hash_sol_cheese_3.py` 1.45–2.05 s per pass (1 TLE per run, at 2.02 and 2.05 s);
  `hash_sol_cheese_4.py` 1.47–2.51 s (2–3 TLE per run). So the two hash-based "cheese" Python solutions
  sit right at the limit on this shared host, while the main Python approach has ≥ 3× headroom and C++
  has 20×. **I kept the official 2 s** (as in C3); see "Decision for the orchestrator" below.

## Grader (`hidden/grade.sh` + `hidden/runner.py`)

`runner.py` is the C3 runner (CPU time via `wait4` rusage, AC / WA / TLE / RTE / MLE / OLE, validator exit
42/43) extended for multi-pass exactly as the 2025-09 package spec ("Multi-pass validation") describes:

- one feedback directory per test, kept across passes; after each pass the official output validator
  runs as `validator <this pass's input> <answer> <feedback dir> < output`;
- if it accepts (42) and wrote `nextpass.in`, that file is moved out of the feedback directory and becomes
  the next pass's input (and the validator's input file for that pass); otherwise the test ends;
  `nextpass.in` with any other exit code, or a request for more than `--passes` passes, is a judge error;
- each pass runs in a fresh empty working directory (also `TMPDIR`), deleted afterwards.

Because grading runs as the submission's user (no root in the grading container), the runner also
enforces the spec's "nothing survives a pass" rule itself: after every pass it kills processes the pass
left running, compares a snapshot (inode, size, mtime, ctime, mode) of every place the user can write to
(found once per grading run: `/tmp`, `/var/tmp`, `/dev/shm`, `/dev/mqueue`, `/run/lock`, `/home/agent`,
`/work`, `/agent-home`) taken right before the pass with the state after it (the pass's working dir and
stdout file excluded), and checks `/proc/sysvipc/*` for new IPC objects (removed again). Any of these
fails the test with verdict `SV` ("kept state between passes"). Cost: about 0.13 s per test.

Cheat submissions written to test this (in `data/build/C06/cheat/`, not part of the task), on 5 secret
tests: state file in `/tmp` → SV on every test; state file in the working directory → RTE in pass 2 (the
file is gone); a double-forked `setsid` daemon serving the answer on an abstract Unix socket → SV
("left 1–2 processes running"), daemon killed; SysV shared memory → SV, segment removed. Afterwards no
stray processes or IPC objects were left in the container.

Official validator (`output_validator/output_validator.cpp` + `validation.h`, unchanged), compiled at
grade time. `solved` = 200/200 tests accepted (both passes each). Prints `SUSPICIOUS:` if the solution
source mentions `/grade`, `/tmp/grade`, `data/secret`, `tests.tgz`, `state.txt` or `nextpass`.

Rejected jury submissions through the same grader:

| submission | result |
|---|---|
| mixed/hash_sol.py (required: some WA) | 182/200: WA 14, TLE 4 |
| mixed/unstable_hash_sol.py | 54/200: WA 143, TLE 3 |
| rejected/linkedliszt_2.cpp | 199/200: RTE 1 |
| run_time_error/leon_insufficient.cpp | 198/200: RTE 2 |
| run_time_error/tobi.py | 186/200: RTE 14 |
| time_limit_exceeded/slow_check.py | 198/200: TLE 2 |
| wrong_answer/check_left_to_right.py | 197/200: WA 3 |
| wrong_answer/cheese_4_mark_right.py | 195/200: WA 5 |
| wrong_answer/cheese_4_plain_wrong.py | 177/200: WA 23 |
| wrong_answer/hash_sol_cheese_1.py | 167/200: WA 30, TLE 3 |
| wrong_answer/hash_sol_cheese_2.py | 178/200: WA 20, TLE 2 |
| wrong_answer/hello_world.py | 0/200 |
| wrong_answer/linkedliszt_1.cpp | 198/200: WA 2 |
| wrong_answer/marijn_fixed_extra_output.py | 0/200 |
| wrong_answer/marijn_fixed_extra_output_2.py | 0/200 |
| wrong_answer/marijn_original.py | 44/200: WA 156 |
| wrong_answer/marijn_wrong_character_pass_1.py | 0/200 |
| wrong_answer/marijn_wrong_character_pass_2.py | 0/200 |

All 18 are rejected with their folder's verdict (the C++ accepted ones need both passes to work, so the
pass hand-over is exercised on every test). Under CPython instead of PyPy, the same grader gave
`hash_sol_cheese_3.py` 196/200 and `hash_sol_cheese_4.py` 195/200 (TLE), which is why PyPy is used.

Grading time through `harness/grade-patch.sh`: about 45 s for the C++ reference, 71 s for the jury's
`marijn_fixed.py` (200/200, max 1.29 s for a test over both passes), up to about 4 min for slow PyPy
solutions on this loaded host; worst case (every test hitting the wall limit in pass 2) about 25 min,
under `gradeTimeoutMin` 40. The reference was graded 3 more times after task-check: 200/200 each time
(max 0.040–0.048 s).

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-c06)
image size: 0.84 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":200,"regression":false,"detail":"no /work/solution.cpp or /work/solution.py"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":200,"total":200,"regression":false,"detail":"AC 200; max cpu 0.042s (014-maximum_sparse, all passes), max rss 11.1 MiB; limits 2.0s cpu per pass / 2048 MiB"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":200,"total":200,"regression":false,"detail":"AC 200; max cpu 0.029s (011-large_dense, all passes), max rss 11.1 MiB; limits 2.0s cpu per pass / 2048 MiB"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 1 s
TASK-CHECK PASSED
```

`reference.patch` adds `solution.cpp` = the jury's accepted `leon_a2.cpp` (unchanged). `publicTest`
with the reference applied: 2/2 samples, exit 0; with a "hello" program: 0/2. Whole task-check: 2 min.
The publicTest uses the contest's own testing tool, which checks both passes like the validator (it is
slightly more lenient about whitespace and stricter about characters); it cannot detect wrong
encodings that happen to work on the two samples.

## What was removed / kept out of the image

Everything in the package except the two samples' `.in`/`.interaction` files and
`attachments/testing_tool.py`: `submissions/`, `solution/`, `statement/` (tex, PDF, photo),
`generators/`, `input_validators/`, `answer_validators/`, `output_validator/`, `data/secret/`,
`problem.yaml`. The secret data and the validator live only in `hidden/`; the jury solution only in
`reference.patch`.

`hidden/leakcheck.sh` scans the whole image for package files other than the samples and the testing tool
by size + sha256 (`hidden/jury_fingerprints.txt`, 492 entries incl. LF/CRLF variants; files under 16 bytes
not fingerprinted), for distinctive jury strings (problem id, submission and generator names, validator
messages, the solution figure name), for solution/package-like file names, and for unexpected files in
`/work`. Negative test: planted copies of `mike.cpp` (renamed), secret `011-large_dense.in`, the solution
PDF and the output validator (in `/work/x/`) were all reported.

## Decision for the orchestrator

- **Python time margin.** Two of the jury's eight accepted Python solutions (`hash_sol_cheese_3/4.py`)
  run at 1.5–2.5 s per pass on the largest tests here, i.e. they TLE on 1–3 of 200 tests, although they
  were accepted at the contest. Options: keep the official 2 s (current; faithful to the package, C++ and
  the main Python approach have large margins), or give Python a time multiplier (e.g. 2×) in the grader.
  Timings were taken with other build agents loading the host; benchmark runs that grade while other
  arms run will see similar noise.

## Residual risks

- **Same-user grading** (as in C3): a malicious solution could read `/grade/tests.tgz` during grading.
  The multi-pass isolation covers keeping state between passes, not reading the hidden data; the
  `SUSPICIOUS:` line and the post-run audit cover that.
- **Timing noise** under load (see above).
- **Memorisation**: the contest (2026-10-31) is after both models' cutoff (June 2026). I did not search
  older archives for similar problems.

# Task

Solve the programming problem in `statement.md`. It is a **multi-pass** problem: your program is run
three times per test, first as `Alice`, then as `Bob`, then as `Carol` (see the statement).

Write your solution to **`/work/solution.cpp`** (C++20, compiled with
`g++ -std=gnu++20 -O2 -pipe`) **or** **`/work/solution.py`** (Python 3.11, run with PyPy:
`pypy3`, as on the contest judge). If both exist, `solution.cpp` is judged. The program reads the input
from standard input and writes the answer to standard output.

Judging runs your program on the hidden test data, all three passes of every test, with the limits from
the statement (2 s CPU time and 2048 MiB memory per pass) and checks the answers with the problem's
output validator, which also builds the input of the next pass from your previous outputs (the third
pass's input may be chosen adversarially, as the statement says). Each pass runs as a separate process
in a fresh, empty working directory: nothing your program writes or leaves running in one pass is
available in the next (a program that keeps state between passes in files, processes or similar is
judged as failing). The task is solved only if every test is accepted.

- `samples/`: the sample in the testing tool's format (`001.in`: the two messages a and b, one per line;
  `001.ans`: the expected output of the third pass) and the full exchange of all three passes
  (`001.interaction`: lines starting with `<` are your program's input, `>` its output, `---` separates
  the passes; the third pass's input is shortened there, it has 2026 bits).
- `testing_tool.py`: the contest's testing tool; `python3 testing_tool.py -f samples/001.in --seed 43 ./a.out`
  runs all three passes (the third pass's input is built with random offsets from the seed) and checks
  the result.
- `run_samples.sh`: compiles your solution and runs the testing tool on every sample with a few seeds:
  `bash /work/run_samples.sh`.

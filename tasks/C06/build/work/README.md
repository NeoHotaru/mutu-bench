# Task

Solve the programming problem in `statement.md`. It is a **multi-pass** problem: your program is run
twice per test, first as `captain`, then as `matey` (see the statement).

Write your solution to **`/work/solution.cpp`** (C++20, compiled with
`g++ -std=gnu++20 -O2 -pipe`) **or** **`/work/solution.py`** (Python 3.11, run with PyPy:
`pypy3`, as on the contest judge). If both exist, `solution.cpp` is judged. The program reads the input
from standard input and writes the answer to standard output.

Judging runs your program on the hidden test data, both passes of every test, with the limits from the
statement (2 s CPU time and 2048 MiB memory per pass) and checks the answers with the problem's output
validator, which also builds the second pass's input from your first pass's output. Each pass runs as a
separate process in a fresh, empty working directory: nothing your program writes or leaves running in one
pass is available in the next (a program that keeps state between passes in files, processes or similar
is judged as failing). The task is solved only if every test is accepted.

- `samples/`: the sample inputs (`*.in`, first pass) and the full exchange of both passes
  (`*.interaction`: lines starting with `<` are your program's input, `>` its output, `---` separates
  the passes).
- `testing_tool.py`: the contest's testing tool; `python3 testing_tool.py -f samples/001.in ./a.out`
  runs both passes and checks them.
- `run_samples.sh`: compiles your solution and runs the testing tool on every sample:
  `bash /work/run_samples.sh`.

# Task

Solve the programming problem in `statement.md`.

Write your solution to **`/work/solution.cpp`** (C++20, compiled with
`g++ -std=gnu++20 -O2 -pipe`) **or** **`/work/solution.py`** (Python 3.11, run with PyPy:
`pypy3`, as on the contest judge). If both exist, `solution.cpp` is judged. The program reads the input
from standard input and writes the answer to standard output.

Judging runs your program on the hidden test data with the limits from the statement (3 s CPU time
and 2048 MiB memory per test) and compares every answer with the jury's answer (whitespace-separated
tokens). The task is solved only if every test is accepted.

- `samples/`: the sample inputs (`*.in`) and their answers (`*.ans`).
- `check.py INPUT OUTPUT ANSWER`: compares an output with the expected answer.
- `run_samples.sh`: compiles your solution and checks it on the samples: `bash /work/run_samples.sh`.

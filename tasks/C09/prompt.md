Solve the following competitive programming problem. The statement is also in `/work/statement.md`.

Write your solution to **`/work/solution.cpp`** (C++20, compiled with `g++ -std=gnu++20 -O2 -pipe`)
**or** **`/work/solution.py`** (Python 3.11, run with PyPy: `pypy3`, as on the contest judge). If both
exist, `solution.cpp` is judged. The program reads standard input and writes standard output.

Your solution is judged on the hidden official test data with the limits below (CPU time and memory
per test) and the problem's output validator; the task counts as solved only if every test is accepted.
The samples are in `/work/samples/` (the `.ans` files show one valid answer; any valid answer is
accepted). `bash /work/run_samples.sh` compiles your solution and checks it on the samples with
`/work/check.py`.

---

# Lawn Stripes

- Time limit: 1 second (CPU time per test)
- Memory limit: 1024 MiB

Lawn stripes are drawn using a roller to flatten grass blades in a particular direction and impart a
sheen that, at a distance, is distinguishable from blades flattened in another direction. This is
typically for aesthetic appeal.

We are going to draw lawn stripes in our square garden using a roller in any of the 4 cardinal
directions. The roller must stay on the lawn throughout. The final direction of a piece of lawn is
determined by the last time the roller ran over it, including starting from or finishing there.

*(Figure omitted: "Illustration of Sample Input 1." It shows the 4 × 4 lawn of Sample 1 with each
square coloured by its direction (Right, Left, Up, Down), the roller drawn at its starting square in the
top-right corner, and the path of Sample Output 1 as a dashed line ending at row 2, column 1.)*

Given a description of the lawn and the starting point of the roller, determine how to draw the
pattern.

## Input

- The first line of input contains the width and depth in metres of the lawn, n (1 ≤ n ≤ 100).
- The second line of input contains the row and column of the roller, r and c (1 ≤ r, c ≤ n).
- Each of the next n lines contains n characters from `(l|r|u|d)` giving the desired direction of a
  square metre of lawn.

## Output

If it is not possible to draw the pattern, output `impossible`. Otherwise, demonstrate a solution in
under 10n² moves by outputting the number of moves to use on one line, followed by the moves on the
remaining lines.

Each move consists of a distance in metres d and a direction from `(l|r|u|d)`. A roller following the
instructions must roll over every square metre without leaving the lawn.

## Sample 1

Input:

```
4
1 4
rrrd
llll
rrru
ulll
```

Output:

```
8
3 l
3 r
3 d
3 l
1 u
3 r
1 u
3 l
```

## Sample 2

Input:

```
2
1 1
rd
ul
```

Output:

```
impossible
```

---

Source: UKIEPC 2026 (UK and Ireland Programming Contest), problem L "Lawn Stripes", author Robin Lee.
License: CC BY-SA.

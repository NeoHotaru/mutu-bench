Solve the following competitive programming problem. The statement is also in `/work/statement.md`.

Write your solution to **`/work/solution.cpp`** (C++20, compiled with `g++ -std=gnu++20 -O2 -pipe`)
**or** **`/work/solution.py`** (Python 3.11, run with PyPy: `pypy3`, as on the contest judge). If both
exist, `solution.cpp` is judged. The program reads standard input and writes standard output.

Your solution is judged on the hidden official test data with the limits below (CPU time and memory
per test); every answer is compared with the jury's answer. The task counts as solved only if every
test is accepted. The sample is in `/work/samples/`. `bash /work/run_samples.sh` compiles your
solution and checks it on the sample with `/work/check.py`.

---

# Bust Blasting

- Time limit: 1 second (CPU time per test)
- Memory limit: 1024 MiB

Charlie the CNC miller is a cad with a capital 'C'. He is going to clone a valuable statue of a
famous voxel-based video game character, and you are going to help him.

The voxel shape is defined by three photos Charlie took, which have been traced into the form of
simple, axis-aligned (but potentially concave) polygons representing front (xy), side (zy), and top
(xz) views of the statue respectively.

The meaning of "axis-aligned" here is that every edge of every polygon is parallel with one of the
X/Y/Z axes.

Any 3-dimensional point not contained by all three polygon projections will be *blasted out of
existence* leaving only the true form, which may consist of multiple pieces or no pieces at all.

*(Figure omitted: "Illustration of a complex statue." It shows three grid drawings side by side, the
front, side and top outlines of a bust, each an axis-aligned polygon.)*

Calculate the volume of the final statue.

## Input

The input consists of three lines of input, each giving one view as a two-dimensional, axis-aligned
polygon in anti-clockwise order, with integer coordinates measured in centimetres.

- First, the number of points, n_i (4 ≤ n ≤ 100).
- Thereafter, n_i pairs of integers u_ij and v_ij for all 1 ≤ j ≤ n_i (−10 000 ≤ u, v ≤ 10 000).

It is guaranteed that for all adjacent vertices a and b, u_ia = u_ib or v_ia = v_ib. No three
consecutive vertices are collinear.

## Output

Output the integer total volume of the resulting shape(s) in cubic centimetres.

## Sample 1

Input:

```
4 0 0 10 0 10 10 0 10
4 5 7 15 7 15 15 5 15
4 11 6 11 12 6 12 6 6
```

Output:

```
72
```

---

Source: UKIEPC 2026 (UK and Ireland Programming Contest), problem B "Bust Blasting", author Robin
Lee. License: CC BY-SA.

The following bug was reported against the repository in `/work` (SymPy). Fix it.
Your work is checked with hidden regression tests, together with the repository's existing tests.

---

# Regression: sign inference makes Abs and sqrt return negative values for integer expressions

### Description

Core sign inference incorrectly treats a sign-changing rational expression as always negative. This silently makes `Abs` and `sqrt` return negative values and causes incorrect `sign`, inequality, and `Piecewise` evaluation.

### Reproducer

```python
from sympy import Abs, Rational, Symbol, sign, sqrt

n = Symbol('n', integer=True, nonnegative=True)
f = 1/(2*n - 1) - Rational(1, 2)

print(Abs(f).subs(n, 1))
print(sqrt(f**2).subs(n, 1))
print(sign(f).subs(n, 1))
print(Abs(f.subs(n, 1)))

```

Actual output on current master:

```text
-1/2
-1/2
-1
1/2
```

Expected output:

```text
1/2
1/2
1
1/2
```

At `n = 1`, `f` is exactly `1/2`. The denominator `2*n - 1` is never zero for integer `n`, so all allowed inputs are valid. Evaluating the same absolute value before or after substitution gives opposite signs.

Also, `f.is_negative` and `f < 0` incorrectly evaluate to `True`. Consequently, `Piecewise((1, f < 0), (2, True)).subs(n, 1)` returns `1` instead of `2`, and `simplify(Abs(f) + f)` returns `0` instead of retaining the dependence on `n`.

This is a regression: older SymPy releases give the expected output.

### Environment and validation

- CPython 3.14, Windows, Python integer ground types.
- Locally reproduced in five fresh processes with different hash seeds.
- Also reproduced for `1/(k*n - 1) - Rational(1, k)` with `k = 4, 6, 8`.
- All 14 existing tests in `sympy/core/tests/test_exprtools.py` pass using SymPy's built-in test runner.

---

Maintainer note: sign results that SymPy gets right today must be kept; only the unsound conclusions have to go
(the existing core tests check several of the correct ones). Where the sign of such an expression is not the same
for every allowed value of its symbols, nothing must be concluded about it.

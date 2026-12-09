#!/usr/bin/env bash
# BS3 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Lines only the fix (reference.patch) or its tests contain; none of them exists in the base tree.
cat > /tmp/bs3-markers <<'M'
test_monotonic_sign_discontinuous_integer_domain
test_monotonic_sign_safe_functions
Only use endpoint inference for known monotonic functions
does not imply monotonicity between them
Extract affine coefficients without expansion
The argument must stay in the real domain
Restricted nonpolynomial sign inference
fix regression in `monotonic_sign`
M
hits=$(grep -rIlF -f /tmp/bs3-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/bs3-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"
# exprtools of the base defines no linear_coeffs (the fix moves it there from solveset).
grep -q '^def linear_coeffs' /work/sympy/core/exprtools.py && say "exprtools.py already has linear_coeffs"

# 2. Another sympy anywhere (a released sympy in site-packages or a pip cache could carry the fix).
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work \) -prune -o \
  -type f -name exprtools.py -path '*sympy/core/*' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of sympy: $(echo $others)"
pip_sympy=$(/opt/venv/bin/pip list 2>/dev/null | awk 'tolower($1)=="sympy"{print $2}')
[ "$pip_sympy" = "1.15.0.dev0" ] || say "sympy in the venv is '$pip_sympy', expected the editable /work install"

[ $leak = 0 ] && echo "leakcheck BS3: clean"
exit $leak

# BB3 build log (babel #18369 / #18355 / #18512)

**Result: not built.** The track-B order was BB5, BS8, BB6, BB3, BS1, to stop once 3 tasks pass
task-check; BB5, BS8 and BB6 passed, so BB3 was not started (no image, no task folder).

Notes from reading the issues (2026-12-08), for whoever builds it later:
- #18369's second snippet (`for (let i = 0; i < 2; f.push(() => i), i++)`) is said to log `0`, but the
  fixer commented that by the spec it logs `1` (the update runs in the next iteration's copy). The
  statement must not keep the issue's wrong expectation for that snippet; check which value the PR's
  exec tests assert.
- #18512's issue has a "Possible solution" section naming both plugins' `t.isMemberExpression` checks
  and `@babel/helper-skip-transparent-expression-wrappers`; it must be removed.

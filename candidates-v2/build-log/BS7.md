# BS7 build log (hugo #15590 → PR #15637)

**Result: built, TASK-CHECK PASSED (2026-12-08).** Image `mutu-bench/task-bs7` 1.75 GB content (8.24 GB disk
usage). Build 26 min cold (first version), 6.7 min for the final warm-up change. Details in
`tasks/BS7/VALIDATION.md`.

- Recency: issue 2026-11-14; earlier community PRs #15591 and #15592 (2026-11-14, closed) are inside the window,
  so no older public code.
- Base `7f0b4416`, parent of squash `4918c1cf`. Go 1.27.5 (official image, pinned by digest), module cache
  pre-filled, then `GOPROXY=off`.
- First image warmed the tests of every package: build cache 15 GB (3.92 GB content / 22.8 GB disk). Rebuilt
  warming only `./tpl/... ./hugolib/...`: 1.75 GB / 8.24 GB. Old image removed.
- Hidden: 6 of the PR's tests fail on the base (core issue + rebuilds + unused-template report + the
  `all.txt`→`robots.txt` case from the PR description); 3 pass on the base and serve as guards (in base_pass).
- Statement: the issue unchanged, plus maintainer notes from the PR description for the cases the hidden tests
  cover beyond the issue's example (other suffix-only templates, rebuilds, unused report, special purpose
  templates). No fix mechanism disclosed.
- Baseline: 1914 tests/subtests in 3 identical base runs (network-dependent tests fail on base, excluded).
- task-check: PASSED (base 0/6; reference 6/6 twice); third reference grade 6/6.

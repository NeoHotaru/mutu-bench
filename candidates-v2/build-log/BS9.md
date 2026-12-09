# BS9 build log (jackson-core #1849 → PR #1850)

**Result: built, TASK-CHECK PASSED (2026-12-08).** Image `mutu-bench/task-bs9` 1.00 GB (content; 3.49 GB disk
usage), build 9 min 13 s cold. Details in `tasks/BS9/VALIDATION.md`.

(Earlier note, kept: a previous builder could not start BS9 because Docker went down on 2026-12-08 ~20:57.)

What was done:
- Recency: issue 2026-11-30, PR #1850 2026-11-30 → merged 12-03; no other PR or patch for #1849.
- Base `67c8f294` (3.x), parent of squash `c5e2707d`. Work-tree export, one base commit, nothing force-added.
- Image: OpenJDK 17 (Debian) + the repo's `./mvnw` (Maven 3.9.11); parent pom 3.4.0-SNAPSHOT from Central
  snapshots (pom only). Full suite run once at build time, then offline (`-o`).
- Hidden tests: `keywordFollowedByStructureAtRoot`, `keywordFollowedByStructureInContainer`,
  `AsyncNaNHandlingTest::nonStdNumberFollowedByStructure` (all fail on base, pass with the reference).
  Dropped `keywordFollowedByNonAscii` (a separate multi-byte UTF-8 / error-token-text change the maintainer added
  during review; not reported, exact error token text is a design choice).
- Statement: issue text, commit id / snapshot version removed; one maintainer note for NaN/Infinity (from the PR
  description) because a kept hidden test covers it.
- Regression baseline: 2416 tests passing in 3 identical offline base runs.
- task-check: PASSED (base 0/3; reference 3/3 twice); a third reference grade also 3/3. publicTest 57 s.

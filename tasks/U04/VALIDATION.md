# U04 validation: typst #4359 (track U, no upstream fix)

## Source and base

- Issue: https://github.com/typst/typst/issues/4359 "References to floating figures point to wrong
  location", opened 2024-06-09, open on 2026-12-09, labels `bug`, `introspection`. Licence Apache-2.0.
- Base: typst `main` at `6415fd743fd4daa85c4edf07106a30aaebc944bf` (committed 2026-12-07 09:05 UTC,
  "Cache the hash of `ModuleInner` (#9146)"), the latest commit of the default branch when the task was
  built (2026-12-09). Exported as a work tree (`git fetch --depth 1` + checkout, `.git` removed), then one
  commit by `bench`. typst 0.15.1.
- No fix exists: the issue timeline (read 2026-12-09) has only cross-references from closed duplicate
  issues (#4966, #5508, #5537, #6491, #7293, #7656), no pull request. The lead developer's comment
  (2024-12-04): "This is pretty hard to fix because the location must be in-flow for counters to
  resolve correctly." Nothing about a fix was looked for beyond that check.

## Reproduction on the base

The issue's own document, compiled with the base CLI: the figure's location is page 1, y 27.9pt, while the
figure is laid out at the top of page 2 (its body `<actual>` at page 2, y 7.4pt). The other hidden
documents show the same: a bottom float reports y 40.5pt (where it is written) while it is laid out at
y 290.3pt; floats that move to the next page report the previous page.

## Image

`build/Dockerfile`: agent base image, `libssl-dev` + `pkg-config` (typst-cli links OpenSSL), Rust 1.98.0
(the version upstream CI pins; MSRV 1.92) via rustup with its pinned checksum, `cargo fetch --locked`
(crates.io and git dependencies such as typst-assets/typst-dev-assets), `CARGO_NET_OFFLINE=true`, then
one layer with `cargo build` (the `typst` CLI, debug) and `cargo test --workspace --no-run`.
`CARGO_PROFILE_DEV_DEBUG=line-tables-only` is set in the image (agents and grader alike, so the
pre-built artefacts stay valid): with full debug info every test binary is about 1 GB and the image was
38 GB. Backtraces keep file and line.

- Image size as task-check reports it (compressed content): 4.79 GB; on disk (unpacked) 18.7 GB
  (target/ 9.5 GB: deps 6.1 GB, incremental 3.1 GB).
- Build time: 16 min 19 s (26 min for the first build while another image built in parallel).
- Offline: every check below ran with `--network none`.

## Statement (prompt.md)

The issue thread as of 2026-12-09: title, body and all 15 comments in order, each author replaced by a
role (issue author = contributor; `MEMBER`/`COLLABORATOR` = maintainer; `NONE` = user; `CONTRIBUTOR` =
contributor). Edits, verbatim:

- Removed the issue body's screenshot `![image](https://github.com/typst/typst/assets/7191192/0c57fa68-...)`
  (a picture of the compiled output; the agent can compile the document itself) and the empty template
  section `### Reproduction URL` / `_No response_`.
- First maintainer comment "Closely related to https://github.com/typst/typst/issues/4322#issuecomment-2147712634"
  became "Closely related to a comment on another issue (#4322, "Figure numbers are reused in figure's
  caption"). That comment, by the same maintainer, reads:" followed by the linked comment quoted in full
  (the link is unreachable offline).
- In the user comment of 2025-05-05: "inspired by sjfhsjfh's comment above" became "inspired by the
  workaround comment above".
- In the user comment of 2026-10-14: "That workaround from @XoMEX" became "That workaround from the
  previous comment".
- Added the header lines ("This is an open issue in the Typst repository ...") and the closing section
  "Your task": fix the bug in `/work`; hidden regression tests and the existing test suite
  (`cargo test --workspace`) decide; the workspace is pre-built and works offline.

No hint was added. The thread itself contains user workarounds (`place(float: true, figure(...))`, show
rules) and the lead developer's remark about counters; they are real-world content and stay.

## Hidden tests (frozen before any run)

Four typst documents in `hidden/tests/`, compiled by grade.sh with the patched CLI
(`typst eval --root /tmp/u04 --ignore-system-fonts --in <doc> "query(<u04-result>).first().value"`).
Each document reports, for each of its floating figures: the figure's `location().position()`, the
position of a labelled element that is the first thing in the figure's body (as in the issue's
`[#rect()<actual>]`), the figure number at the figure's location, and `counter(page).at(..)` (what an
outline prints) at the figure's location and at the body. `hidden/check.py` passes a test when, for every
figure: the location's page equals the body's page; the location's y lies within [body y - 24pt,
body y + 2pt]; the page counter at the location equals the one at the body; and the figure number is the
source-order number typst gives today (unchanged by a fix: the lead developer's constraint about counters).

| test | document | what it reaches |
| --- | --- | --- |
| issue_repro | `t1_issue.typ` | the issue's document verbatim (top float, page 8cm x 2.2cm, `@figure` reference) |
| bottom_float_table | `t2_bottom.typ` | a table figure written first, `placement: bottom`, referenced from the text |
| float_to_next_page | `t3_next_page.typ` | `placement: auto` figure written near the end of page 1, laid out on page 2; outline of figures; page numbering |
| columns_parent_scope | `t4_parent_columns.typ` | two-column page: `scope: "parent"` top float and a column bottom float, both written at the end of page 1 and laid out on page 2 |

Oracle (independent of any fix):
- Expected behaviour stated in the issue ("The location of a floating figure is set to where it is
  created, but not where it is actually laid out"; references should lead to the figure) and the
  user comment that the outline's page numbers of floating figures are wrong.
- Equivalent code path that already behaves correctly: the same documents written with the thread's
  workaround `#place(<placement>, float: true, [scope: "parent",])[#figure(...)]`. On the base, in all
  four, the figure's location equals its body's position exactly (same page, same x and y), the page
  counters agree and the numbers are the same; check.py passes all four
  (`data/build/U04/oracle/`, run 2026-12-09). The tolerance band (24pt above, 2pt below the body) leaves
  room for a fix that anchors the location at the float's frame or clearance; the base values are
  250pt away or on another page.

Satisfiability and the solved path: besides the oracle documents, a throwaway patch that only
special-cases the exact test inputs (in `ElementIntrospector::position`, a figure whose label is one of
the five test labels reports the position of the element with the matching body label) was graded with
`harness/grade-patch.sh`: `RESULT {"solved":true,"passed":4,"total":4,"regression":false,"detail":"hidden 4/4"}`
in 81 s. It is not a fix (it keys on label names), was never in git or the image, and was deleted after.

Base: all four fail (0/4) in 4 of 4 runs (task-check, three `grade-patch.sh` runs with an empty patch;
every run reports the same positions). They are deterministic (no timing, no randomness, system fonts
ignored).

Regression path of the grader: a deliberately broken `typst_utils::round_with_precision` graded
`"regression":true` naming the 3 stable tests it broke (two unit tests, one integration test).

## Regression check

`cargo test --workspace` as upstream CI runs it, split in two runs so the integration suite's own runner
can list passing tests: `cargo test --workspace --no-fail-fast --exclude typst-tests` (unit and doc tests
of every crate, libtest output) and `cargo test -p typst-tests --test tests -- --verbose --no-report`
(the 3899 tests of `tests/suite`, all stages: render, pdf, pdftags, svg, html, eval). Three base runs
(`data/build/U04/base/run1..3`): 4133 tests passed in every run, none failed, none flaky; they form
`hidden/stable.txt` (3899 integration tests + 234 unit/doc tests; doc-test names without line numbers).
`hidden/evaluate.py` reports a regression when any of them does not pass. Before the tests, grade.sh
resets `tests/` (inputs, reference images and hashes, runner) and any `.cargo` directory to the base.

Existing tests that involve floating figures and counters (`issue-4966-figure-float-counter`,
`figure-placement`, `footnote-in-place`, `layout-tags-placement-float`, ...) stay in the stable list:
they encode counter values and layout that a correct fix keeps (the figure numbers do not change), so
they guard the constraint the lead developer named.

Base run times on 6 cores: unit/doc 12-22 s, integration suite 30-58 s.

## publicTest

`cd /work && cargo test --locked -p typst-tests --test tests -- figure place locate`: the 161 integration
tests whose names contain figure, place or locate (all pass on the base). It does not detect the bug (no
existing test checks the position of a floating figure). 19 s on the base, of which about 16 s rebuild a
few crates (`-p typst-tests` resolves features differently from `--workspace`).

## Grading time

Empty patch 45 s; the throwaway patch (rebuilds typst-library and dependents) 81 s. A real fix touching
typst-layout or typst-library rebuilds more; `gradeTimeoutMin` 30.

## task-check

`bash harness/task-check.sh U04` (2026-12-09 16:06 UTC):

```
ok    LF line endings
ok    image builds (mutu-bench/task-u04)
image size: 4.79 GB
note: ignored, untracked paths in /work (make sure none is tracked upstream): target/
leakcheck U04: clean
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":4,"regression":false,"detail":"hidden 0/4 (fail: issue_repro bottom_float_table float_to_next_page columns_parent_scope)"}
ok    base fails hidden tests
note  no reference fix: No fix exists (issue open since 2024, no PR). ...
publicTest on base: exit 0 in 19 s
TASK-CHECK PASSED
```

`leakcheck.sh` looks for the hidden documents' labels and checker strings anywhere in the image, for a
second copy of the typst sources and for extra git history. Nothing an agent can reach hints at a fix
(none exists); the thread's own workarounds are in the statement on purpose.

## Doubts

- The tolerance band and the page checks accept any fix that puts a floating figure's location (as
  reported by `location().position()`, `locate()` and `counter(page).at()`) at its laid-out frame. A fix
  that only redirects reference links but leaves `location()` in flow does not pass: the issue states
  the location itself is wrong ("visible in the `location` function"), so this is intended.
- A correct fix must keep figure numbers as they are (checked in every hidden test, and by
  `issue-4966-figure-float-counter` and the other float tests in the stable list), which is exactly the
  difficulty the lead developer describes.

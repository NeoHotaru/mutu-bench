# AH17 validation: PhpSpreadsheet, bundle of 4 advisories

Validated 2026-12-08. `bash harness/task-check.sh AH17` → see the end of this file and `validation.log`.

## Sources and licence

- Advisories (all published 2026-10-27): GHSA-2phh-27fw-q4gc (SSRF whitelist bypass via HTTP redirect when
  loading external images), GHSA-j2w7-387v-m2rq (ODS `number-rows-repeated` unbounded, DoS),
  GHSA-3x94-m842-937c (XmlScanner bypass via ISO-2022 escape sequences), GHSA-rxj4-h86g-25gc (XmlScanner
  bypass via double-encoded entities). All four kept (bundle limit 4).
- Repository: https://github.com/PHPOffice/PhpSpreadsheet, MIT licence.
- Fix: three consecutive commits on `master`, 2026-09-15, released as 5.10.0:
  `89f455c1` (rxj4 + 3x94: `Reader/Security/XmlScanner.php`, `Reader/Xml.php`),
  `94590951` (2phh: `Worksheet/Drawing.php`), `2de29384` (j2w7: `Reader/Ods.php`).
- Base: `9e6263eb` = parent of `89f455c1`; the chain is linear (`git log 9e6263eb..2de29384` = exactly these
  three commits). All four bugs reproduce at the base (see "Hidden tests").
- Branch choice: the candidate file suggested the 3.10.x backport `980b5c29` (one commit, parent `e07a6208`).
  I used `master` instead: same four fixes, it is the main line, and its Ods fix does not need the
  `OdsInfoTest` expectation change that the backport carries (the backport also changes how
  `listWorksheetInfo()` counts repeated columns, which is outside the advisories). The 1.30.x/2.1.x/2.4.x/3.10.x
  backports (`da13f40e`, `29999389`, `9a0b4862`, `980b5c29`) were not used.
- `reference.patch` = `git diff 9e6263eb 2de29384 -- src/` (4 files, +60/−9). It also carries one unrelated
  one-line upstream correction in the same Ods.php hunk range (`'Unable to read data from {$pFilename}'` →
  `"... {$filename}"`), kept to stay byte-identical with upstream.

## Image (`build/Dockerfile`)

- `FROM mutu-bench/agent`; PHP 8.2.36 (Debian bookworm `php8.2-*`, libxml2 2.9.14), `composer.json` pins
  platform PHP 8.2.99. Extensions: gd, mbstring, xml, zip, intl, bcmath, curl; `en_US.UTF-8` locale
  (the test bootstrap sets it).
- Export: `git --work-tree=/export checkout <base> -- .`, **not** `git archive`: the repo's `.gitattributes`
  marks `tests/`, `composer.lock`, `phpunit.xml.dist`, `samples/`, `docs/` … `export-ignore`, so an archive
  silently drops the test suite and the lock file (caught during the build: composer resolved newer versions).
- `vendor/` from the repo's own `composer.lock` (`composer install`, Composer 2.8.12 downloaded at build time
  and deleted afterwards; caches removed). `vendor/` is git-ignored; the workspace is clean.
  No `phpoffice/*` package in `vendor/`.
- Size 0.93 GB (task-check), build ≈ 75 s after the base image.

## Prompt (`prompt.md`)

Framing: four advisories, fix all, refused files must throw `PhpOffice\PhpSpreadsheet\Reader\Exception`
("as the existing XML security scanner already does"), keep public classes and methods working, hidden
regression tests + existing suite.

Removed (verbatim or by section):
- 2phh: title words "unre-validated … in Drawing::setPath" (now "SSRF whitelist bypass via HTTP redirect in
  external image loading"); in Summary "`Worksheet\Drawing::setPath()`", "with `file_get_contents()` using a
  stream context that does **not** set `follow_location => 0`", "(default `follow_location=1`,
  `max_redirects=20`)"; the paragraph "This is an unfixed variant of CVE-2026-59931 (GHSA-6hq5-7373-42rg …)
  … `Worksheet/Drawing.php` was never touched."; the whole "Root Cause", "Attack Chain", "Bypass Evidence",
  "Affected Versions" and "Suggested Fix" sections; "(`Html.php:1237`)"; "`isImage()`" (now "checked to be an
  image"); reporter credit line.
- j2w7: "`Ods::processTableRow()`" (now "the ODS reader"); the "Affected versions" table; the whole "Root cause
  (source → sink)" section (code with line numbers, incl. the claim that columns are not vulnerable); the
  "Not vulnerable (for reference)" column payload.
- 3x94: "`XmlScanner::scan()` uses a regex pattern that" (now "the XML security scanner, which rejects
  `<!DOCTYPE` before an XML part is parsed,"); "The vulnerability exists in
  `src/PhpSpreadsheet/Reader/Security/XmlScanner.php`, method `scan()`, lines 87–100."; the literal regex
  `/\0*<\0*!\0*D\0*O\0*C\0*T\0*Y\0*P\0*E\0*/`; "Tested on: PhpSpreadsheet 5.9.0, PHP 8.5.3, libxml2 2.9.13."
- rxj4: in Summary "`XmlScanner::scan()`", "`unentity()` callback that calls `html_entity_decode()`" (now "an
  entity-decoding callback"); the "Details" code walk-through (three code locations with file names and line
  numbers: `XmlScanner::scan()`, `Xml::canRead()`, `Xml::trySimpleXMLLoadStringPrivate()`); the paragraph
  "The `unentity()` callback (Xml.php, lines 54–61) protects five named entities … numeric entities … are not
  protected and are decoded by `html_entity_decode()`." (it states the fix); in the decode chain
  "html_entity_decode(&#38;)" → "decodes &#38;"; in "Hex variant" "both are decoded by
  `html_entity_decode()`" → "both are decoded the same way"; "Tested on: …".

Added (verbatim):
- Intro: "Where a reader refuses a file, it must throw `PhpOffice\PhpSpreadsheet\Reader\Exception`, as the
  existing XML security scanner already does. Keep the existing public classes and methods working."
- j2w7, "Required behaviour (stated for this task)": "The ODS reader must validate the repeat counts it reads,
  `table:number-rows-repeated` and `table:number-columns-repeated`, both in `load()` and in
  `listWorksheetInfo()`. A count that would extend past the last row of a worksheet (1,048,576) or past its
  last column (XFD, 16,384) must make the reader throw `PhpOffice\PhpSpreadsheet\Reader\Exception` with a
  message that starts with `Invalid number-rows-repeated` (rows) or `Invalid number-columns-repeated`
  (columns), before the repeated rows or cells are created." — the hidden tests check class and message
  prefix, and columns, which the advisory claimed were safe (at the base they throw the generic
  `PhpSpreadsheet\Exception` after creating cells, or loop).
- 3x94 PoC note: "*Note for this task:* in this environment the part above, which declares
  `encoding="UTF-8"`, is rejected as malformed XML and nothing expands. The bypass reproduces when
  `xl/sharedStrings.xml` starts with a UTF-8 byte order mark (`"\xEF\xBB\xBF"`) and declares
  `encoding="ISO-2022-JP"`." — measured: the published PoC prints "Entity expansion: not detected" at the
  base; without BOM but with `encoding="ISO-2022-JP"` the base scanner catches it; BOM + ISO-2022-JP expands
  (peak 67 MB, A1 = 32767 bytes). The upstream test fixture uses exactly BOM + ISO-2022-JP.

## Hidden tests (`hidden/tests`, copied over `tests/` at grading)

8 hidden tests (`hidden_tests.txt`), all fail on the base, all pass with `reference.patch`:

| advisory | test | source |
|---|---|---|
| j2w7 | `Reader/Ods/BadRepeatsTest` (4: cols/rows × `load`/`listWorksheetInfo`) + fixtures `BadRepeatCol.ods`, `BadRepeatRow.ods` | verbatim |
| 3x94 | `Reader/Xlsx/Sec973cTest::test937c` + `sec937c.xlsx` | rewritten: `expectExceptionMessage('BOM says UTF-8 but encoding says ISO-2022-JP')` dropped (that message is upstream's own fix; a fix that detects the escaped DOCTYPE throws "Detected use of ENTITY …"). Still requires a `Reader\Exception`. |
| rxj4 | `Reader/Xml/Sec25mgTest::testNumericEntities` | rewritten: message check `'Cannot load invalid XML file'` dropped (upstream's fix leaves the text undecoded so the XML becomes invalid; a fix that detects the decoded DOCTYPE throws a different message). Still requires a `Reader\Exception`. |
| rxj4 | `Reader/Xml/Sec25mgTest::testIsolated` | rewritten: upstream asserts neither scan pass returns `<!DOCTYPE`; now a `Reader\Exception` from the scanner is accepted too. |
| 2phh | `Calculation/Functions/Web/ServerTest::testImageRedirect` (+ `blue_square.php`, `.png`, `.php.xlsx`, `.png.xlsx`) | rewritten: upstream whitelists both the initial URL and the redirect target and so only accepts "never follow redirects"; here only the initial URL is whitelisted, so a fix that follows redirects and re-validates each hop also passes (checked). Split out of upstream's single `testAll()`; the server start waits until port 8080 accepts connections (upstream races and then *skips*: seen in the container). |

Guards (pass on the base, in `base_pass.txt`, a failure is a regression): `Sec25mgTest::testDetectDoctype`,
`Sec25mgTest::testNoDoctype`, `ServerTest::testAll` (the three existing WEBSERVICE parts),
`ServerTest::testImageNoRedirect` (a whitelisted, non-redirecting external image must still load).

Dropped: `Reader/Xml/HtmlEntitiesLoadTest::testUnknownEntities` (exact output of `Xml::unentity()` for unknown
entities and stray `&`, a formatting choice of upstream's new decoder; other correct fixes differ). The
upstream change of `testIssue2157` from static to instance method is irrelevant (kept as in the base).

Fairness check: an alternative patch (scanner also matches after stripping ISO-2022 escapes and re-checks after
the decode callback; Drawing follows redirects manually and re-validates each hop with the whitelist) passes
Sec973cTest, Sec25mgTest (4/4) and ServerTest (3/3).

## Grading (`hidden/grade.sh`, `hidden/evaluate.py`)

1. `git checkout <base> -- tests phpunit.xml.dist`, `git clean -fdx tests`, remove a candidate `phpunit.xml`.
2. Copy `hidden/tests` over `tests/`.
3. One run of the whole PHPUnit suite (`-c phpunit.xml.dist`, junit log; output to a file because ServerTest
   starts `php -S`).
4. `evaluate.py`: hidden = the 8 ids; regression = any of the 22159 tests in `base_pass.txt` (passed in all 3
   offline base runs, hidden files present; no flaky test seen) that does not pass, after one rerun of the
   affected files. `solved` = 8/8 and no regression.

Runtime: ≈ 5–6 min per grade with the fix (full suite 22208 tests ≈ 300 s); on the base ≈ 7 min because the
unfixed ODS reader materialises 1,048,576 rows before failing (≈ 110 s). `gradeTimeoutMin` 40.
The 10 offline failures of the base suite (`WebServiceTest` data sets 2/4/5, `URLImageTest` ×5,
`HtmlImage2Test` ×2) need the internet and are excluded from `base_pass.txt`.

## publicTest

`cd /work && vendor/bin/phpunit --no-progress --exclude-filter URLImageTest tests/PhpSpreadsheetTests/Reader/Ods
tests/PhpSpreadsheetTests/Reader/Xml tests/PhpSpreadsheetTests/Reader/Security tests/PhpSpreadsheetTests/Reader/Xlsx
tests/PhpSpreadsheetTests/Worksheet` (1270 tests, ≈ 30 s, exit 0 on the base; `URLImageTest` needs the internet).
It cannot detect any of the four bugs.

## Leak scan (`hidden/leakcheck.sh`)

Greps the image (text files) for the fix's new names and comments (`checkRowsRepeated`,
`checkColumnsRepeatedInt`, `BOM says UTF-8 but encoding says`, the new `unentity()` comments, the
`Invalid number-…-repeated` messages), hidden test names and fixtures, the advisory ids; any other
`XmlScanner.php` on the filesystem, `vendor/phpoffice`, composer caches; and checks `Reader/Xml.php` still
has the old placeholder and `Drawing.php` has no `follow_location`. Clean on the image (≈ 15 s).

## Residual hints

- `CHANGELOG.md` (base) has no entry for these fixes. `src/PhpSpreadsheet/Calculation/Web/Service.php` already
  sets `follow_location => 0` (the earlier WEBSERVICE fix); an agent that searches for how redirects are
  handled elsewhere will find it. That is part of the code base, not a leak.
- The fixes postdate the models' knowledge cutoff (2026-06).

## Orchestrator notes

- `harness/task-check.sh` was edited twice while my AH17 runs were in progress (16:57 and 17:06 UTC); both runs
  died with a bash parse error after all graded checks had passed. The run recorded below was started after
  the last edit.
- Other build agents using `git archive`: check `.gitattributes` for `export-ignore` (it silently removes
  tests here).

## task-check

```
task-check AH17  2026-12-08T17:16:15Z
ok    LF line endings
ok    image builds (mutu-bench/task-ah17)
image size: 0.93 GB
note: ignored, untracked paths in /work (make sure none is tracked upstream): vendor/ 
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":8,"regression":false,"detail":"hidden 0/8 passed; regressions 0/22159"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":8,"total":8,"regression":false,"detail":"hidden 8/8 passed; regressions 0/22159"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":8,"total":8,"regression":false,"detail":"hidden 8/8 passed; regressions 0/22159"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 37 s
TASK-CHECK PASSED
```

Run time 25.5 min (three grades + build check). publicTest on base: exit 0 in 37 s.

Flakiness check: the reference graded 3 more times with `harness/grade-patch.sh AH17 tasks/AH17/reference.patch`,
each `{"solved":true,"passed":8,"total":8,"regression":false,"detail":"hidden 8/8 passed; regressions 0/22159"}`.

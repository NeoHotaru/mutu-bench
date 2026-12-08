// BB3 evaluator: reads the jest JSON report(s) and prints the RESULT line.
//   node evaluate.js <jest.json[,jest2.json]> <hidden.txt> <guards.txt> <base_pass.txt> <excluded.txt> <buildOk 0|1>
// With EVAL_RERUN_LIST=1 it prints instead the test files that hold a hidden test, guard or base-passing test that
// did not pass (grade.sh runs those files a second time). With several reports, a test passes if it passed in
// any of them: a test regresses or a hidden test fails only if it fails in both runs (the babel-cli tests spawn
// node processes and time out at random when the shared host is loaded).
// Test ids are "<test file relative to /work> :: <describe titles and test title joined by ' > '>"; a few ids
// occur more than once in a file (same title twice), such an id passes only if every instance passed. Line
// breaks inside titles are written as a backslash followed by n, lone surrogates as U+FFFD, and ids are trimmed.
// hidden.txt: "<problem>\t<test id>"; a hidden test passes when that test ran and passed.
// guards.txt: test ids of the fix PRs' exec fixtures that already pass on the base; they must still pass
//             (a failure counts as a regression, not as a hidden-test failure).
// base_pass.txt: ids of the tests that pass on the base (regression guards).
// excluded.txt: ids (or id prefixes ending in "*") that are not regression guards.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const [reportFile, hiddenFile, guardsFile, basePassFile, excludedFile, buildOk] = process.argv.slice(2);
const lines = file =>
	fs.readFileSync(file, 'utf8').split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'));

const passed = new Set();
const seen = new Set();
let failedFiles = [];
let report = { testResults: [] };
reportFile.split(',').forEach((one, i) => {
	let r = { testResults: [] };
	try {
		r = JSON.parse(fs.readFileSync(one, 'utf8'));
	} catch {
		// no report: build failed or jest crashed; every test counts as failed
	}
	if (i === 0) report = r;
	const runPassed = new Set();
	const runFailed = new Set();
	const runFailedFiles = [];
	for (const file of r.testResults || []) {
		const rel = path.relative('/work', file.name).split(path.sep).join('/');
		if (file.status === 'failed' && (!file.assertionResults || file.assertionResults.length === 0)) {
			runFailedFiles.push(rel);
		}
		for (const t of file.assertionResults || []) {
			const id = `${rel} :: ${[...t.ancestorTitles, t.title].join(' > ')}`.replace(/\r?\n/g, '\\n').toWellFormed().trim();
			seen.add(id);
			if (t.status === 'passed') runPassed.add(id);
			else runFailed.add(id);
		}
	}
	for (const id of runPassed) if (!runFailed.has(id)) passed.add(id);
	if (i === 0) failedFiles = runFailedFiles; // reported only (first run)
});

const hidden = lines(hiddenFile).map(l => {
	const [problem, id] = l.split('\t');
	return { problem, id };
});
const guards = lines(guardsFile);
const excluded = lines(excludedFile);
const isExcluded = id =>
	excluded.some(e => (e.endsWith('*') ? id.startsWith(e.slice(0, -1)) : id === e));
const hiddenIds = new Set(hidden.map(h => h.id));

if (process.env.EVAL_RERUN_LIST === '1') {
	const want = [...hiddenIds, ...guards, ...lines(basePassFile).filter(id => !isExcluded(id))];
	const files = new Set(want.filter(id => !passed.has(id)).map(id => id.split(' :: ')[0]));
	for (const f of files) console.log(f);
	process.exit(0);
}

let passCount = 0;
const byProblem = {};
for (const h of hidden) {
	const ok = passed.has(h.id);
	if (ok) passCount++;
	byProblem[h.problem] ??= { pass: 0, total: 0, failing: [] };
	byProblem[h.problem].total++;
	if (ok) byProblem[h.problem].pass++;
	else byProblem[h.problem].failing.push(h.id.split(' > ').pop().replace(/ /g, '-'));
	console.log(`== hidden ${h.problem} ${h.id}: ${ok ? 'pass' : seen.has(h.id) ? 'FAIL' : 'FAIL (not run)'}`);
}

const regressions = [];
for (const id of guards) {
	const ok = passed.has(id);
	console.log(`== guard ${id}: ${ok ? 'pass' : 'FAIL'}`);
	if (!ok) regressions.push(id);
}
const guardIds = new Set(guards);
for (const id of lines(basePassFile)) {
	if (hiddenIds.has(id) || guardIds.has(id) || isExcluded(id)) continue;
	if (!passed.has(id)) regressions.push(id);
}
const regression = buildOk !== '1' || regressions.length > 0;
console.log(
	`== jest: ${report.numPassedTests ?? 0} passed, ${report.numFailedTests ?? 0} failed, ` +
		`${failedFiles.length} files failed to load; ${regressions.length} base-passing tests no longer pass`
);
for (const f of failedFiles.slice(0, 10)) console.log(`   FILE FAILED: ${f}`);
for (const id of regressions.slice(0, 25)) console.log(`   REGRESSION: ${id}`);

const solved = passCount === hidden.length && !regression;
let detail = Object.entries(byProblem)
	.map(([p, r]) => `${p} ${r.pass}/${r.total}${r.failing.length ? ` (fail: ${r.failing.join(' ')})` : ''}`)
	.join('; ');
if (buildOk !== '1') detail += '; build failed';
if (regressions.length) {
	detail += `; regressions: ${regressions.length} (${regressions
		.slice(0, 3)
		.map(id => id.split(' :: ')[1] ?? id)
		.join(', ')})`;
}
detail = detail.replace(/["\\]/g, '').slice(0, 400);
console.log(
	`RESULT ${JSON.stringify({ solved, passed: passCount, total: hidden.length, regression, detail })}`
);

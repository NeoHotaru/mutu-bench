// BB5 evaluator: reads the mocha JSON report and prints the RESULT line.
//   node evaluate.js <mocha.json> <hidden.txt> <base_pass.txt> <excluded.txt> <buildOk 0|1>
// hidden.txt: one sample name per line ("<problem>\t<suite> <sample>"); a hidden test passes when the
// one test whose full title starts with "rollup <suite> <sample>: " passed.
// base_pass.txt: full titles of the tests that pass on the base (regression guards).
// excluded.txt: sample prefixes that are not regression guards (their expectations changed upstream).
'use strict';
const fs = require('node:fs');
const [reportFile, hiddenFile, basePassFile, excludedFile, buildOk] = process.argv.slice(2);
const lines = file =>
	fs.readFileSync(file, 'utf8').split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'));

let report = { passes: [], failures: [], pending: [], tests: [] };
try {
	report = JSON.parse(fs.readFileSync(reportFile, 'utf8'));
} catch {
	// no report: build failed or mocha crashed; every test counts as failed
}
// Form samples with several formats re-run one randomly chosen format "from the cache", so that
// title changes from run to run: compare it without the format.
const normalise = title => title.replace(/ generates \w+ from the cache$/, ' generates * from the cache');
const passed = new Set(report.passes.map(t => normalise(t.fullTitle)));
const failed = new Set(report.failures.map(t => normalise(t.fullTitle)));

const hidden = lines(hiddenFile).map(l => {
	const [problem, sample] = l.split('\t');
	return { problem, sample };
});
const excluded = lines(excludedFile);
const isHiddenTitle = title => hidden.some(h => title.startsWith(`rollup ${h.sample}: `));
const isExcluded = title => excluded.some(prefix => title.startsWith(`rollup ${prefix}: `));

let passCount = 0;
const byProblem = {};
for (const h of hidden) {
	const prefix = `rollup ${h.sample}: `;
	const titles = [...passed, ...failed].filter(t => t.startsWith(prefix));
	const ok = titles.length > 0 && titles.every(t => passed.has(t));
	if (ok) passCount++;
	byProblem[h.problem] ??= { pass: 0, total: 0, failing: [] };
	byProblem[h.problem].total++;
	if (ok) byProblem[h.problem].pass++;
	else byProblem[h.problem].failing.push(h.sample.replace(/^function /, ''));
	console.log(`== hidden ${h.problem} ${h.sample}: ${ok ? 'pass' : titles.length ? 'FAIL' : 'FAIL (not run)'}`);
}

const regressions = [];
for (const title of lines(basePassFile).map(normalise)) {
	if (isHiddenTitle(title) || isExcluded(title)) continue;
	if (!passed.has(title)) regressions.push(title);
}
const regression = buildOk !== '1' || regressions.length > 0;
console.log(
	`== regression suite: ${report.passes.length} passed, ${report.failures.length} failed; ` +
		`${regressions.length} base-passing tests no longer pass`
);
for (const title of regressions.slice(0, 25)) console.log(`   REGRESSION: ${title}`);

const solved = passCount === hidden.length && !regression;
let detail = Object.entries(byProblem)
	.map(([p, r]) => `${p} ${r.pass}/${r.total}${r.failing.length ? ` (fail: ${r.failing.join(' ')})` : ''}`)
	.join('; ');
if (buildOk !== '1') detail += '; build failed';
if (regressions.length) {
	detail += `; regressions: ${regressions.length} (${regressions
		.slice(0, 3)
		.map(t => t.replace(/^rollup /, '').split(':')[0])
		.join(', ')})`;
}
detail = detail.replace(/["\\]/g, '').slice(0, 400);
console.log(
	`RESULT ${JSON.stringify({ solved, passed: passCount, total: hidden.length, regression, detail })}`
);

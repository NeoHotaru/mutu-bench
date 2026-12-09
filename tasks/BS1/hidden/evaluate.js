// BS1 evaluator: reads cargo's build messages and the test output(s), prints the RESULT line.
//   node evaluate.js <exes.json> <test.txt[,test2.txt]> <hidden.txt> <guards.txt> <base_pass.txt> <excluded.txt> <buildOk>
// Test ids are "<package dir>:<target kind>:<target name> :: <test name>" (package dir relative to /work, "." for
// the root crate); exes.json (cargo --message-format=json) maps each test binary to its package and target.
// With EVAL_RERUN_LIST=1 it prints instead the names of the hidden tests, guards and base-passing tests that did
// not pass (grade.sh runs them a second time). With several outputs a test passes if it passed in any of them.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const [exesFile, testFiles, hiddenFile, guardsFile, basePassFile, excludedFile, buildOk] = process.argv.slice(2);
const lines = file =>
	fs.readFileSync(file, 'utf8').split('\n').map(l => l.trim()).filter(l => l && !l.startsWith('#'));
const read = file => {
	try {
		return fs.readFileSync(file, 'utf8');
	} catch {
		return '';
	}
};

const labelOf = new Map();
for (const line of read(exesFile).split('\n')) {
	if (!line.startsWith('{')) continue;
	let m;
	try {
		m = JSON.parse(line);
	} catch {
		continue;
	}
	if (m.reason !== 'compiler-artifact' || !m.executable || !m.profile?.test) continue;
	const dir = path.relative('/work', path.dirname(m.manifest_path)) || '.';
	labelOf.set(path.basename(m.executable), `${dir}:${m.target.kind[0]}:${m.target.name}`);
}

const passed = new Set();
const seen = new Set();
for (const file of testFiles.split(',')) {
	let label = '?';
	for (const raw of read(file).split('\n')) {
		const line = raw.replace(/\x1b\[[0-9;]*m/g, '').trimEnd();
		const run = /^\s+Running (.+) \((.+)\)$/.exec(line);
		if (run) {
			const exe = path.basename(run[2]);
			label = labelOf.get(exe) ?? `?${exe.replace(/-[0-9a-f]{16}$/, '')}`;
			continue;
		}
		const t = /^test (.+) \.\.\. (ok|FAILED|ignored)\b/.exec(line);
		if (!t) continue;
		const id = `${label} :: ${t[1]}`;
		seen.add(id);
		if (t[2] === 'ok') passed.add(id);
	}
}

// Builder aid: EVAL_DUMP_PASSED=<file> writes every passing test id (used to make base_pass.txt).
if (process.env.EVAL_DUMP_PASSED && process.env.EVAL_RERUN_LIST !== '1') {
	fs.writeFileSync(process.env.EVAL_DUMP_PASSED, [...passed].sort().join('\n') + '\n');
}

const hidden = lines(hiddenFile).map(l => {
	const [problem, id] = l.split('\t');
	return { problem, id };
});
const guards = lines(guardsFile);
const excluded = new Set(lines(excludedFile));
const basePass = lines(basePassFile).filter(id => !excluded.has(id));
const testName = id => id.split(' :: ')[1];

if (process.env.EVAL_RERUN_LIST === '1') {
	const want = [...hidden.map(h => h.id), ...guards, ...basePass];
	const names = new Set(want.filter(id => !passed.has(id)).map(testName));
	for (const n of names) console.log(n);
	process.exit(0);
}

let passCount = 0;
const failing = [];
for (const h of hidden) {
	const ok = passed.has(h.id);
	if (ok) passCount++;
	else failing.push(testName(h.id).split('::').pop());
	console.log(`== hidden ${h.id}: ${ok ? 'pass' : seen.has(h.id) ? 'FAIL' : 'FAIL (not run)'}`);
}
const regressions = [];
for (const id of guards) {
	const ok = passed.has(id);
	console.log(`== guard ${id}: ${ok ? 'pass' : 'FAIL'}`);
	if (!ok) regressions.push(id);
}
const special = new Set([...hidden.map(h => h.id), ...guards]);
for (const id of basePass) if (!special.has(id) && !passed.has(id)) regressions.push(id);
const regression = buildOk !== '1' || regressions.length > 0;
console.log(`== tests seen: ${seen.size}, passed: ${passed.size}; ${regressions.length} base-passing tests no longer pass`);
for (const id of regressions.slice(0, 25)) console.log(`   REGRESSION: ${id}`);

const solved = passCount === hidden.length && !regression;
let detail = `${passCount}/${hidden.length} hidden`;
if (failing.length) detail += ` (fail: ${failing.join(' ')})`;
if (buildOk !== '1') detail += '; build failed';
if (regressions.length) {
	detail += `; regressions: ${regressions.length} (${regressions.slice(0, 3).map(testName).join(', ')})`;
}
detail = detail.replace(/["\\]/g, '').slice(0, 400);
console.log(
	`RESULT ${JSON.stringify({ solved, passed: passCount, total: hidden.length, regression, detail })}`
);

#!/usr/bin/env node
// Screening verdicts (PLAN.md section 2): a candidate is dropped when both solo arms (1 and 2, one run each,
// 30-minute cap) solved it within 20 minutes; otherwise it is kept. Runs must have passed the audit.
//   node harness/screen-verdict.mjs [screen folder] [--threshold 20]
// Writes screen-verdicts.json next to the runs and prints a table. Uses report.mjs's results.json.
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const dir = (args.find((a) => !a.startsWith('--')) ?? 'F:/mutu-bench-data/runs/screen').replace(/\\/g, '/');
const ti = args.indexOf('--threshold');
const threshold = ti >= 0 ? Number(args[ti + 1]) : 20;

spawnSync(process.execPath, [join(HERE, 'report.mjs'), dir], { stdio: 'ignore' });
const file = join(dir, 'results.json');
if (!existsSync(file)) { console.error(`no results in ${dir}`); process.exit(1); }
const rows = JSON.parse(readFileSync(file, 'utf8')).filter((r) => !r.smoke);

const byTask = new Map();
for (const r of rows) {
  if (r.arm !== 1 && r.arm !== 2) continue;
  const t = byTask.get(r.task) ?? {};
  // Keep the latest run per arm (a re-run after a quota hit replaces the earlier one).
  if (!t[r.arm] || t[r.arm].startedAt < r.startedAt) t[r.arm] = r;
  byTask.set(r.task, t);
}

const fast = (r) => r && r.solved && r.audit === 'pass' && r.timeToSolveMin !== '' && Number(r.timeToSolveMin) <= threshold;
const fmt = (r) => (!r ? 'missing' : r.audit !== 'pass' ? `audit ${r.audit}` : r.solved ? `solved ${r.timeToSolveMin} min` : `not solved (${r.passed}/${r.total})`);
const verdicts = [];
for (const [task, t] of [...byTask].sort()) {
  const complete = t[1] && t[2];
  const verdict = !complete ? 'pending' : fast(t[1]) && fast(t[2]) ? 'drop' : 'keep';
  verdicts.push({ task, verdict, arm1: fmt(t[1]), arm2: fmt(t[2]),
    refusals: (t[1]?.refusals ?? 0) + (t[2]?.refusals ?? 0) + (t[1]?.softRefusals ?? 0) + (t[2]?.softRefusals ?? 0) });
}
writeFileSync(join(dir, 'screen-verdicts.json'), JSON.stringify({ threshold, at: new Date().toISOString(), verdicts }, null, 2));
for (const v of verdicts) console.log(`${v.task.padEnd(6)} ${v.verdict.padEnd(8)} arm1 ${v.arm1.padEnd(24)} arm2 ${v.arm2.padEnd(24)}${v.refusals ? ` refusals ${v.refusals}` : ''}`);

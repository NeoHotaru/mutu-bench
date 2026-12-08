#!/usr/bin/env node
// Grades every 5-minute snapshot of a run (identical snapshots are graded once) and writes the
// time-to-solve curve to grade/curve.json. The final snapshot is graded too if run.mjs did not.
//   node harness/grade-run.mjs <runDir|folder> [...] [--final-only]
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const BASH = process.env.BENCH_BASH ?? ['D:/download/Git/bin/bash.exe', 'C:/Program Files/Git/bin/bash.exe'].find((p) => existsSync(p)) ?? 'bash';
const finalOnly = process.argv.includes('--final-only');

function grade(taskId, patchFile, flag) {
  // The flag goes in BENCH_FLAG, never as an argument: Git Bash started from node brace-expands arguments
  // (`hitcon{x}` arrives as `hitconx`) and reads "@..." arguments as response files.
  const g = spawnSync(BASH, [join(HERE, 'grade-patch.sh'), taskId, patchFile],
    { encoding: 'utf8', maxBuffer: 1 << 28, env: { ...process.env, BENCH_FLAG: flag } });
  const line = (g.stdout ?? '').split('\n').filter((l) => l.startsWith('RESULT ')).pop();
  return { result: line ? JSON.parse(line.slice(7)) : { solved: false, error: 'no RESULT' }, log: (g.stdout ?? '') + (g.stderr ?? '') };
}

function gradeRun(runDir) {
  const meta = JSON.parse(readFileSync(join(runDir, 'meta.json'), 'utf8'));
  const flagFile = join(runDir, 'secret', 'flag');
  const flag = existsSync(flagFile) ? readFileSync(flagFile, 'utf8').trim() : '';
  const snapDir = join(runDir, 'snapshots');
  // Tasks with a slow grader (task.json curveStepMin, e.g. F5's 7-minute rebuild) grade only every Nth minute.
  const taskFile = join(HERE, '..', 'tasks', meta.taskId, 'task.json');
  const step = existsSync(taskFile) ? Number(JSON.parse(readFileSync(taskFile, 'utf8')).curveStepMin ?? 1) : 1;
  const labels = readdirSync(snapDir).filter((f) => f.endsWith('.patch')).map((f) => f.slice(0, -6))
    .filter((l) => !finalOnly || l === 'final')
    .filter((l) => l === 'final' || step <= 1 || Number(l.slice(1)) % step === 0)
    .sort((a, b) => (a === 'final') - (b === 'final') || a.localeCompare(b));
  const byContent = new Map();
  const curve = [];
  for (const label of labels) {
    const patchFile = join(snapDir, `${label}.patch`);
    const content = readFileSync(patchFile, 'utf8');
    const out = join(runDir, 'grade', `${label}.json`);
    let result;
    if (existsSync(out)) result = JSON.parse(readFileSync(out, 'utf8'));
    else if (byContent.has(content)) result = { ...byContent.get(content), sameAs: byContent.get(content).label };
    else {
      const g = grade(meta.taskId, patchFile, flag);
      result = g.result;
      writeFileSync(join(runDir, 'grade', `${label}.log`), g.log);
    }
    writeFileSync(out, JSON.stringify(result, null, 2));
    if (!byContent.has(content)) byContent.set(content, { ...result, label });
    const minute = label === 'final' ? Math.round((meta.wallSeconds ?? 0) / 6) / 10 : Number(label.slice(1));
    curve.push({ label, minute, solved: !!result.solved, passed: result.passed ?? 0, total: result.total ?? 0, regression: !!result.regression, bytes: Buffer.byteLength(content) });
  }
  const firstSolved = curve.find((c) => c.solved);
  const summary = { runId: meta.runId, timeToSolveMin: firstSolved ? firstSolved.minute : null, finalSolved: !!curve.find((c) => c.label === 'final')?.solved, curve };
  writeFileSync(join(runDir, 'grade', 'curve.json'), JSON.stringify(summary, null, 2));
  return summary;
}

const dirs = [];
const collect = (d) => {
  if (existsSync(join(d, 'meta.json'))) { dirs.push(d); return; }
  for (const e of readdirSync(d, { withFileTypes: true })) if (e.isDirectory()) collect(join(d, e.name));
};
for (const t of process.argv.slice(2).filter((a) => !a.startsWith('--'))) collect(t);
for (const d of dirs) {
  const s = gradeRun(d);
  console.log(`${s.finalSolved ? 'SOLVED' : 'unsolved'}  ${s.runId}  time-to-solve ${s.timeToSolveMin ?? '-'} min  (${s.curve.length} snapshots)`);
}

#!/usr/bin/env node
// Grades every 5-minute snapshot of a run (identical snapshots are graded once) and writes the
// time-to-solve curve to grade/curve.json. The final snapshot is graded too if run.mjs did not.
// Continuous-score tasks (task.json scoring.type "continuous", track R) grade snapshots on the first
// scoring.curveSubset hidden inputs (BENCH_GRADE_SUBSET), the final patch on all of them (final.json) and
// on the same subset (final-subset.json), and write a score-over-time curve instead of time-to-solve.
//   node harness/grade-run.mjs <runDir|folder> [...] [--final-only]
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const BASH = process.env.BENCH_BASH ?? ['D:/download/Git/bin/bash.exe', 'C:/Program Files/Git/bin/bash.exe'].find((p) => existsSync(p)) ?? 'bash';
const finalOnly = process.argv.includes('--final-only');
const SCORE_FIELDS = ['performance', 'rank', 'of', 'percentile', 'relScore', 'rawScore'];

function grade(taskId, patchFile, flag, subset) {
  // The flag goes in BENCH_FLAG, never as an argument: Git Bash started from node brace-expands arguments
  // (`hitcon{x}` arrives as `hitconx`) and reads "@..." arguments as response files.
  const env = { ...process.env, BENCH_FLAG: flag, BENCH_GRADE_SUBSET: subset ? String(subset) : '' };
  const g = spawnSync(BASH, [join(HERE, 'grade-patch.sh'), taskId, patchFile], { encoding: 'utf8', maxBuffer: 1 << 28, env });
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
  const task = existsSync(taskFile) ? JSON.parse(readFileSync(taskFile, 'utf8')) : {};
  const step = Number(task.curveStepMin ?? 1);
  const continuous = task.scoring?.type === 'continuous';
  const subset = continuous ? Number(task.scoring.curveSubset ?? 0) || null : null;
  const labels = readdirSync(snapDir).filter((f) => f.endsWith('.patch')).map((f) => f.slice(0, -6))
    .filter((l) => !finalOnly || l === 'final')
    .filter((l) => l === 'final' || step <= 1 || Number(l.slice(1)) % step === 0)
    .sort((a, b) => (a === 'final') - (b === 'final') || a.localeCompare(b));
  const byContent = new Map();
  // Grades one snapshot once per (content, subset); `name` is the result file in grade/.
  const gradeOnce = (label, name, sub) => {
    const patchFile = join(snapDir, `${label}.patch`);
    const content = readFileSync(patchFile, 'utf8');
    const key = `${sub ?? 'all'}\n${content}`;
    const out = join(runDir, 'grade', `${name}.json`);
    let result;
    if (existsSync(out)) result = JSON.parse(readFileSync(out, 'utf8'));
    else if (byContent.has(key)) result = { ...byContent.get(key), sameAs: byContent.get(key).label };
    else {
      const g = grade(meta.taskId, patchFile, flag, sub);
      result = g.result;
      writeFileSync(join(runDir, 'grade', `${name}.log`), g.log);
    }
    writeFileSync(out, JSON.stringify(result, null, 2));
    if (!byContent.has(key)) byContent.set(key, { ...result, label: name });
    return { result, bytes: Buffer.byteLength(content) };
  };
  const curve = [];
  for (const label of labels) {
    const minute = label === 'final' ? Math.round((meta.wallSeconds ?? 0) / 6) / 10 : Number(label.slice(1));
    if (continuous) {
      if (label === 'final') gradeOnce('final', 'final', null);
      const { result, bytes } = gradeOnce(label, label === 'final' ? 'final-subset' : label, subset);
      const point = { label, minute, valid: result.passed ?? 0, total: result.total ?? 0, bytes };
      for (const f of SCORE_FIELDS) if (result[f] !== undefined) point[f] = result[f];
      if (result.error) point.error = result.error;
      curve.push(point);
      continue;
    }
    const { result, bytes } = gradeOnce(label, label, null);
    curve.push({ label, minute, solved: !!result.solved, passed: result.passed ?? 0, total: result.total ?? 0, regression: !!result.regression, bytes });
  }
  if (continuous) {
    const fin = existsSync(join(runDir, 'grade', 'final.json')) ? JSON.parse(readFileSync(join(runDir, 'grade', 'final.json'), 'utf8')) : {};
    const final = Object.fromEntries(SCORE_FIELDS.filter((f) => fin[f] !== undefined).map((f) => [f, fin[f]]));
    const summary = { runId: meta.runId, continuous: true, curveSubset: subset, timeToSolveMin: null, final, finalValid: `${fin.passed ?? 0}/${fin.total ?? 0}`, curve };
    writeFileSync(join(runDir, 'grade', 'curve.json'), JSON.stringify(summary, null, 2));
    return summary;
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
  if (s.continuous) console.log(`scored  ${s.runId}  performance ${s.final.performance ?? '-'}  rank ${s.final.rank ?? '-'}/${s.final.of ?? '-'}  (${s.curve.length} curve points on ${s.curveSubset ?? 'all'} inputs)`);
  else console.log(`${s.finalSolved ? 'SOLVED' : 'unsolved'}  ${s.runId}  time-to-solve ${s.timeToSolveMin ?? '-'} min  (${s.curve.length} snapshots)`);
}

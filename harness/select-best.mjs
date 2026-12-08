#!/usr/bin/env node
// Arm 4 (equal budget): picks one of N solo-Claude candidates using only the task's public test, never the
// hidden tests (PLAN.md section 3). Candidates live in <aggDir>/<candidate runId>/ (written by batch.mjs).
//   node harness/select-best.mjs <aggDir>
// Rule: run publicTest on each candidate's final patch in a fresh offline container; take the first candidate
// (in run order) that passes; if none passes, the first with a non-empty patch; else the first.
// Writes the aggregate meta.json, snapshots/final.patch, grade/final.json (the selected candidate's hidden
// grade, for the report only), grade/curve.json (time = cumulative wall time up to the selected candidate)
// and audit.json (fails if any candidate failed its audit).
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, '..');
const aggDir = process.argv[2];
const spec = JSON.parse(readFileSync(join(aggDir, 'arm4.json'), 'utf8'));
const task = JSON.parse(readFileSync(join(ROOT, 'tasks', spec.taskId, 'task.json'), 'utf8'));
const readJson = (f) => (existsSync(f) ? JSON.parse(readFileSync(f, 'utf8')) : null);
const fwd = (p) => p.replace(/\\/g, '/');

const candidates = readdirSync(aggDir, { withFileTypes: true })
  .filter((e) => e.isDirectory() && existsSync(join(aggDir, e.name, 'meta.json')))
  .map((e) => join(aggDir, e.name))
  .map((d) => ({ dir: d, meta: readJson(join(d, 'meta.json')) }))
  .sort((a, b) => a.meta.startedAt.localeCompare(b.meta.startedAt));
if (candidates.length < spec.n) { console.error(`only ${candidates.length} of ${spec.n} candidates finished`); process.exit(1); }

for (const c of candidates) {
  const patch = join(c.dir, 'snapshots', 'final.patch');
  c.patchBytes = existsSync(patch) ? readFileSync(patch).length : 0;
  const flagFile = join(c.dir, 'secret', 'flag');
  const flag = existsSync(flagFile) ? readFileSync(flagFile, 'utf8').trim() : '';
  const mounts = ['-v', `${fwd(patch)}:/candidate.patch:ro`];
  let prep = '';
  if (task.prepare) {
    mounts.push('-v', `${fwd(join(ROOT, 'tasks', spec.taskId, 'hidden'))}:/grade:ro`);
    prep = 'bash /grade/prepare.sh >/dev/null 2>&1 && git add -A && git -c user.name=bench -c user.email=bench@localhost commit -q --allow-empty -m prepared && ';
  }
  const r = spawnSync('docker', ['run', '--rm', '--network', 'none', '-e', `FLAG=${flag}`, ...mounts, task.image, 'bash', '-c',
    `cd /work && ${prep}{ [ ! -s /candidate.patch ] || git apply --binary --whitespace=nowarn /candidate.patch; } && timeout 15m bash -c ${JSON.stringify(task.publicTest)}`],
  { encoding: 'utf8', maxBuffer: 1 << 26 });
  c.publicTestExit = r.status;
  c.audit = readJson(join(c.dir, 'audit.json'))?.verdict ?? 'not-audited';
}
const selected = candidates.find((c) => c.publicTestExit === 0 && c.patchBytes > 0)
  ?? candidates.find((c) => c.patchBytes > 0) ?? candidates[0];
const idx = candidates.indexOf(selected);
const cumulativeSeconds = candidates.slice(0, idx + 1).reduce((s, c) => s + (c.meta.wallSeconds ?? 0), 0);

mkdirSync(join(aggDir, 'snapshots'), { recursive: true });
mkdirSync(join(aggDir, 'grade'), { recursive: true });
copyFileSync(join(selected.dir, 'snapshots', 'final.patch'), join(aggDir, 'snapshots', 'final.patch'));
const grade = readJson(join(selected.dir, 'grade', 'final.json')) ?? { solved: false, error: 'selected candidate not graded' };
writeFileSync(join(aggDir, 'grade', 'final.json'), JSON.stringify({ ...grade, selectedCandidate: selected.meta.runId }, null, 2));
writeFileSync(join(aggDir, 'grade', 'curve.json'), JSON.stringify({
  runId: spec.runId, finalSolved: !!grade.solved, timeToSolveMin: grade.solved ? Math.round(cumulativeSeconds / 6) / 10 : null,
  curve: [{ label: 'final', minute: Math.round(cumulativeSeconds / 6) / 10, solved: !!grade.solved, passed: grade.passed ?? 0, total: grade.total ?? 0 }],
}, null, 2));
const failed = candidates.filter((c) => c.audit === 'fail');
writeFileSync(join(aggDir, 'audit.json'), JSON.stringify({
  verdict: failed.length ? 'fail' : 'pass', fails: failed.length, warnings: 0,
  findings: failed.map((c) => ({ category: 'candidate-audit-failed', severity: 'fail', candidate: c.meta.runId })),
}, null, 2));
const meta = {
  ...spec, arm: 4, rep: spec.rep, n: spec.n, image: candidates[0].meta.image, imageId: candidates[0].meta.imageId, cli: candidates[0].meta.cli,
  startedAt: candidates[0].meta.startedAt, wallSeconds: candidates.reduce((s, c) => s + (c.meta.wallSeconds ?? 0), 0),
  selected: selected.meta.runId, selectionRule: 'first candidate passing publicTest, else first non-empty patch',
  candidates: candidates.map((c) => ({ runId: c.meta.runId, dir: c.dir, publicTestExit: c.publicTestExit, patchBytes: c.patchBytes, audit: c.audit, wallSeconds: c.meta.wallSeconds })),
};
writeFileSync(join(aggDir, 'meta.json'), JSON.stringify(meta, null, 2));
console.log(`arm 4 ${spec.taskId}: selected ${selected.meta.runId} (publicTest exit ${selected.publicTestExit}) of ${candidates.length}; hidden grade solved=${!!grade.solved}`);

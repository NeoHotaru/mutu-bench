#!/usr/bin/env node
// Screens tasks one at a time and stops a guarded group as soon as a Claude run in it was stopped by
// Anthropic's safety classifier, so a sensitive track (security fixes) cannot pile up classifier stops
// on the owner's account while nobody watches. Tasks outside the guard still run.
//
//   node harness/screen-guarded.mjs --tasks AH17,AH13,AH04,F2,F1 --guard AH [--name screen] [--limit-min 30]
//
// After each task it searches that task's newest arm-1 run (agent.jsonl and the session files in home.tgz)
// for the classifier notice. A hit skips the remaining tasks whose id starts with a --guard prefix.
// `--check <runDir>` only reports whether that run was stopped.
import { spawnSync } from 'node:child_process';
import { appendFileSync, existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { gunzipSync } from 'node:zlib';

const args = process.argv.slice(2);
const opt = (k, d) => { const i = args.indexOf(`--${k}`); return i >= 0 ? args[i + 1] : d; };
const DATA = (process.env.BENCH_DATA ?? 'F:/mutu-bench-data').replace(/\\/g, '/');
const name = opt('name', 'screen');
const tasks = (opt('tasks', '') || '').split(',').filter(Boolean);
const guard = (opt('guard', '') || '').split(',').filter(Boolean);
const limit = opt('limit-min', '30');
const dir = join(DATA, 'runs', name);
const NOTICE = 'stopped by a safety classifier';

const log = (m) => {
  const l = `[${new Date().toISOString().replace('T', ' ').slice(0, 19)}] guard: ${m}`;
  console.log(l);
  appendFileSync(join(dir, 'batch.log'), l + '\n');
};

function newestArm1(id) {
  if (!existsSync(dir)) return null;
  const pre = `${id.toLowerCase()}-a1-`;
  const runs = readdirSync(dir).filter((d) => d.startsWith(pre)).map((d) => join(dir, d));
  runs.sort((a, b) => statSync(b).mtimeMs - statSync(a).mtimeMs);
  return runs[0] ?? null;
}

function stopped(run) {
  const a = join(run, 'agent.jsonl');
  if (existsSync(a) && readFileSync(a, 'utf8').includes(NOTICE)) return 'agent.jsonl';
  const h = join(run, 'home.tgz');
  if (existsSync(h)) {
    try { if (gunzipSync(readFileSync(h)).includes(NOTICE)) return 'home.tgz'; } catch { /* unreadable archive: no verdict */ }
  }
  return null;
}

if (opt('check')) { console.log(stopped(opt('check')) ?? 'no stop'); process.exit(0); }

let tripped = false;
for (const id of tasks) {
  const guarded = guard.some((g) => id.startsWith(g));
  if (guarded && tripped) { log(`${id} skipped: an earlier guarded task was stopped by the safety classifier`); continue; }
  const r = spawnSync(process.execPath, ['harness/batch.mjs', '--name', name, '--tasks', id, '--steps', '1+2', '--limit-min', limit], { stdio: 'inherit' });
  if (r.status !== 0) log(`${id}: batch exited with ${r.status}`);
  if (!guarded) continue;
  const run = newestArm1(id);
  const hit = run && stopped(run);
  if (hit) { tripped = true; log(`${id}: Claude run ${run} was stopped by the safety classifier (${hit}); remaining ${guard.join('/')} tasks are skipped`); }
  else log(`${id}: no classifier stop in ${run ?? '(no arm-1 run found)'}`);
}
log(`done${tripped ? ' (guard tripped)' : ''}`);

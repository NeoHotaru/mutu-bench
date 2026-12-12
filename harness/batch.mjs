#!/usr/bin/env node
// Runs a batch of tasks through the arms in a fixed, quota-aware schedule, then audits, grades and reports.
//   node harness/batch.mjs --name pilot --tasks A1,A7,B6,B16,C3,D1 [--steps 1+2,3,5] [--rotate] [--reps 1]
//                          [--smoke] [--limit-min M] [--max5h 85] [--max7d 80] [--stop-at-week] [--dry]
//                          [--max5h-codex N] [--max7d-codex N]   (a limit for one provider, e.g. --max7d-claude 100
//                          when Claude extra usage is on; a run that spills into extra usage is not a quota hit)
// Schedule (PLAN.md section 3): arms in one step run in parallel (1+2 use separate quota pools), steps run one
// after another. --rotate shifts the step order per task so no arm always runs when quota is tight.
// Before every step it probes both subscriptions' quota (a tiny request each). It waits for the 5-hour window
// to reset when a run would not fit, and for the weekly reset when the weekly window passes --max7d (or stops
// there with --stop-at-week), so it can run unattended for days. Runs cut off by quota are repeated in later
// passes; re-running the same command resumes too (finished runs are skipped).
import { spawn, spawnSync } from 'node:child_process';
import { appendFileSync, existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { diskStatus } from './diskguard.mjs';
import { probeQuota, quotaKnown } from './quota.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const DATA = (process.env.BENCH_DATA ?? 'F:/mutu-bench-data').replace(/\\/g, '/');
const BASH = process.env.BENCH_BASH ?? ['D:/download/Git/bin/bash.exe', 'C:/Program Files/Git/bin/bash.exe'].find((p) => existsSync(p)) ?? 'bash';
const argv = process.argv.slice(2);
const opt = (n, d) => { const i = argv.indexOf(`--${n}`); return i >= 0 ? argv[i + 1] : d; };
const has = (n) => argv.includes(`--${n}`);
const name = opt('name');
const tasks = (opt('tasks') ?? '').split(',').filter(Boolean);
if (!name || !tasks.length) { console.error('usage: node harness/batch.mjs --name <batch> --tasks A1,B6 [--steps 1+2,3,5] [--rotate] [--reps N] [--smoke] [--limit-min M] [--dry]'); process.exit(2); }
const steps = (opt('steps', '1+2,3,5')).split(',').map((s) => s.split('+').map(Number));
const reps = Number(opt('reps', '1'));
const max5h = Number(opt('max5h', '85'));
const max7d = Number(opt('max7d', '80'));
const limit = (window, p) => Number(opt(`${window}-${p}`, String(window === 'max5h' ? max5h : max7d)));
const batchDir = join(DATA, 'runs', name).replace(/\\/g, '/');
mkdirSync(batchDir, { recursive: true });
const log = (m) => { const l = `[${new Date().toISOString().replace('T', ' ').slice(0, 19)}] ${m}`; console.log(l); appendFileSync(join(batchDir, 'batch.log'), l + '\n'); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const providers = (arm) => (arm === 1 ? ['claude'] : arm === 2 ? ['codex'] : ['claude', 'codex']);

// ---------- quota ----------
function probe() {
  const q = probeQuota();
  appendFileSync(join(batchDir, 'quota.jsonl'), JSON.stringify(q) + '\n');
  return q;
}

/** Largest share of the 5-hour window (percentage points) one run of this arm has used so far; 35 until measured.
 *  Measured as the quota change over the run, so other use of the same subscription makes it conservative. */
function expectedUse(arm, provider) {
  const file = join(batchDir, 'runs.jsonl');
  const deltas = (existsSync(file) ? readFileSync(file, 'utf8').split('\n').filter(Boolean) : [])
    .map((l) => JSON.parse(l))
    .filter((r) => r.arm === arm && !r.quotaHit)
    .map((r) => r.quotaAfter?.[provider]?.fiveHour - r.quotaBefore?.[provider]?.fiveHour)
    .filter((d) => Number.isFinite(d) && d >= 0);
  return deltas.length ? Math.max(5, ...deltas) : 35;
}

async function gate(arms) {
  for (;;) {
    // Disk first: a full drive takes Docker down for everyone (2026-12-08). Wait, and say so, until space is freed.
    const disk = diskStatus();
    if (!disk.ok) { log(`disk: ${disk.message}; waiting 10 min (free space, then the batch continues)`); await sleep(10 * 60_000); continue; }
    const q = probe();
    const need = new Map();
    for (const a of arms) for (const p of providers(a)) need.set(p, (need.get(p) ?? 0) + expectedUse(a, p));
    let waitUntil = 0;
    for (const [p, use] of need) {
      const s = q[p];
      if (!quotaKnown(s)) { log(`quota probe for ${p} failed: ${s?.error || 'no data'}; waiting 10 min`); waitUntil = Math.max(waitUntil, Date.now() + 10 * 60_000); continue; }
      log(`quota ${p}: 5h ${s.fiveHour.toFixed(0)}%, week ${s.week.toFixed(0)}% (this step needs about ${use.toFixed(0)} points of the 5h window)`);
      if (s.week + use / 5 > limit('max7d', p)) {
        if (has('stop-at-week')) { log(`STOP: ${p} weekly quota at ${s.week.toFixed(0)}% (resets ${new Date(s.weekResetsAt).toISOString()})`); process.exit(3); }
        log(`${p} weekly quota at ${s.week.toFixed(0)}%: waiting for the weekly reset`);
        waitUntil = Math.max(waitUntil, s.weekResetsAt + 2 * 60_000);
        continue;
      }
      // A run that needs more than a whole window starts as soon as the window is fresh (else it would wait forever).
      const cap5h = limit('max5h', p);
      if (s.fiveHour + Math.min(use, cap5h - 10) > cap5h) waitUntil = Math.max(waitUntil, s.fiveHourResetsAt + 2 * 60_000);
    }
    if (!waitUntil) return q;
    log(`waiting for quota until ${new Date(waitUntil).toISOString()}`);
    // Look again at least every 30 min: the quota can come back early (a subscription reset card).
    await sleep(Math.min(30 * 60_000, Math.max(60_000, waitUntil - Date.now())));
  }
}

// ---------- runs ----------
function findRun(task, arm, rep, dir = batchDir) {
  if (!existsSync(dir)) return null;
  const prefix = `${task}-a${arm}-r${rep}${has('smoke') ? '-smoke' : ''}-`.toLowerCase().replace(/[^a-z0-9-]/g, '');
  const dirs = readdirSync(dir).filter((d) => d.startsWith(prefix)).sort();
  for (const d of dirs.reverse()) {
    const full = join(dir, d);
    if (existsSync(join(full, 'grade', 'final.json')) && !existsSync(join(full, 'QUOTA_HIT'))) return full;
  }
  return null;
}

function quotaHit(runDir) {
  const text = ['agent.jsonl', 'agent.stderr.log'].map((f) => (existsSync(join(runDir, f)) ? readFileSync(join(runDir, f), 'utf8') : '')).join('\n');
  // With extra usage on, the plan window may reject while the request still runs on extra usage: not a hit.
  for (const line of text.split(/\r?\n/)) {
    if (line.includes('"rate_limit_event"') && /"status":"(rejected|blocked)"/.test(line) && !/"isUsingOverage":true/.test(line)) return true;
  }
  // 'at capacity': provider-side overload that stopped a step (PLAN decision 14, note of 12-12), repeated like a quota hit.
  if (/(usage limit|rate limit reached|limit reached|hit your limit|quota exceeded|exceeded your current quota|model is at capacity)/i.test(text.slice(-20000))) return true;
  return false;
}

function runArm(task, arm, rep, parallel, group = name) {
  return new Promise((resolve) => {
    const args = [join(HERE, 'run.mjs'), '--task', task, '--arm', String(arm), '--rep', String(rep), '--group', group];
    if (has('smoke')) args.push('--smoke');
    if (opt('limit-min')) args.push('--limit-min', opt('limit-min'));
    const child = spawn(process.execPath, args, { stdio: ['ignore', 'pipe', 'pipe'] });
    let out = '';
    child.stdout.on('data', (d) => { out += d; process.stdout.write(d); });
    child.stderr.on('data', (d) => { out += d; process.stderr.write(d); });
    child.on('close', (code) => {
      const runDir = out.trim().split('\n').pop().trim();
      resolve({ task, arm, rep, code, runDir: existsSync(join(runDir, 'meta.json')) ? runDir : null, parallel });
    });
  });
}

/** After a run: mark quota hits, audit, grade snapshots, record quota use. */
function finishRun(task, r, rep, before, after, extra = {}) {
  const hit = quotaHit(r.runDir);
  if (hit) writeFileSync(join(r.runDir, 'QUOTA_HIT'), `${new Date().toISOString()}\n`);
  spawnSync(process.execPath, [join(HERE, 'audit.mjs'), r.runDir], { stdio: 'inherit' });
  spawnSync(process.execPath, [join(HERE, 'grade-run.mjs'), r.runDir], { stdio: 'inherit' });
  appendFileSync(join(batchDir, 'runs.jsonl'), JSON.stringify({ task, arm: r.arm, rep, runDir: r.runDir, parallel: r.parallel, quotaHit: hit, quotaBefore: before, quotaAfter: after, ...extra }) + '\n');
  return hit;
}

/** Arm 4: N solo-Claude candidates one after another (each gated on quota), then select-best.mjs. */
async function runArm4(task, rep) {
  const n = Number(opt('n'));
  if (!n) { log('arm 4 needs --n (from the pilot: mean cost of arm 3 / mean cost of arm 1)'); process.exit(2); }
  const prefix = `${task}-a4-r${rep}${has('smoke') ? '-smoke' : ''}-`.toLowerCase().replace(/[^a-z0-9-]/g, '');
  let aggName = readdirSync(batchDir).filter((d) => d.startsWith(prefix) && !existsSync(join(batchDir, d, 'grade', 'final.json'))).sort().pop();
  if (!aggName) {
    aggName = prefix + new Date().toISOString().replace(/[-:]/g, '').replace(/\..*/, '').replace('T', '-');
    mkdirSync(join(batchDir, aggName), { recursive: true });
    writeFileSync(join(batchDir, aggName, 'arm4.json'), JSON.stringify({ runId: aggName, taskId: task, rep, n, smoke: has('smoke'), group: name }, null, 2));
  }
  const aggDir = join(batchDir, aggName);
  for (let k = 1; k <= n; k++) {
    if (findRun(task, 1, k, aggDir)) continue;
    const before = await gate([1]);
    log(`${task} r${rep}: arm 4 candidate ${k}/${n}`);
    const r = await runArm(task, 1, k, 1, `${name}/${aggName}`);
    if (!r.runDir) { log(`${task} arm 4 candidate ${k}: run failed (exit ${r.code})`); return; }
    if (finishRun(task, r, rep, before, probe(), { arm4Candidate: k, aggDir })) { log(`${task} arm 4 candidate ${k}: QUOTA HIT, will be re-run`); return; }
  }
  spawnSync(process.execPath, [join(HERE, 'select-best.mjs'), aggDir], { stdio: 'inherit' });
  log(`${task} arm 4: done -> ${aggDir}`);
}

// ---------- main ----------
log(`batch ${name}: tasks ${tasks.join(',')}, steps ${steps.map((s) => s.join('+')).join(' -> ')}${has('rotate') ? ' (rotated per task)' : ''}, reps ${reps}${has('smoke') ? ', SMOKE' : ''}`);
const st = spawnSync(BASH, [join(HERE, 'selftest.sh'), join(batchDir, `selftest-${Date.now()}.txt`)], { encoding: 'utf8' });
log(`selftest: ${st.status === 0 ? 'passed' : 'FAILED'}`);
if (st.status !== 0) { console.log(st.stdout); process.exit(1); }

// Several passes, so runs cut short by a quota limit (QUOTA_HIT) are re-run without anyone restarting the batch.
for (let pass = 1, ran = true; ran && pass <= 3; pass++) {
ran = false;
if (pass > 1) log(`pass ${pass}: re-running unfinished runs`);
for (let rep = 1; rep <= reps; rep++) {
  for (const [i, task] of tasks.entries()) {
    // --rotate: the step order shifts per task and per rep, so each task meets every order across reps.
    const order = has('rotate') ? steps.map((_, k) => steps[(k + i + rep - 1) % steps.length]) : steps;
    for (const step of order) {
      const todo = step.filter((arm) => !findRun(task, arm, rep));
      if (!todo.length) { if (pass === 1) log(`${task} r${rep} arms ${step.join('+')}: already done`); continue; }
      if (has('dry')) { log(`DRY ${task} r${rep} arms ${todo.join('+')}`); continue; }
      ran = true;
      if (todo.includes(4)) { await runArm4(task, rep); continue; } // arm 4 always runs alone
      const before = await gate(todo);
      log(`${task} r${rep}: start arms ${todo.join('+')}`);
      const results = await Promise.all(todo.map((arm) => runArm(task, arm, rep, todo.length)));
      const after = probe();
      for (const r of results) {
        if (!r.runDir) { log(`${task} arm ${r.arm}: run failed (exit ${r.code}), see output above`); continue; }
        const hit = finishRun(task, r, rep, before, after);
        log(`${task} arm ${r.arm}: done${hit ? ' (QUOTA HIT: will be re-run)' : ''} -> ${r.runDir}`);
      }
    }
  }
}
}
spawnSync(process.execPath, [join(HERE, 'report.mjs'), batchDir], { stdio: 'inherit' });
log('batch finished');

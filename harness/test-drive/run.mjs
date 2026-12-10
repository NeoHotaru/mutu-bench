#!/usr/bin/env node
// Tests drive-mutucode.mjs's timed research template (track R, arm 3) against the frozen MutuCode build
// (bench-mutucode volume) with stub claude/codex CLIs, offline, on a compressed clock (1 minute = 1 second).
//   node harness/test-drive/run.mjs [scenario ...]      (default: all; scenarios run in parallel, ~5 min)
// Each scenario scripts how long the stub nodes take (STUB_* keys in /bench/stub.json, read by bin/claude and bin/codex) and checks the driver's
// events. Output per scenario in F:/mutu-bench-data/test-drive/<scenario>/ (drive.jsonl, stub.log, server log).
import { spawn, spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { canvasSpec } from '../templates.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const OUT = join((process.env.BENCH_DATA ?? 'F:/mutu-bench-data'), 'test-drive');
const IMAGE = process.env.TEST_IMAGE ?? 'mutu-bench/task-r072';
const CONTINUE = 'You stopped before the time limit. About {MINUTES} minutes remain. Keep working on the task: '
  + 'improve your solution and test it with the local tools. Whatever is in /work when the time runs out is graded.';

const ev = (events, name, pred = () => true) => events.filter((e) => e.event === name && pred(e));
const SCENARIOS = {
  // Explore A gives up early (quick resumes), Explore B is stopped at 150 (never steered), Integrate starts then,
  // the review is queued behind Integrate's turn and delivered when it ends, Integrate is resumed until the end.
  normal: {
    env: {},
    check: (e, log) => [
      ['no plan steer', ev(e, 'steer', (x) => x.node === 'Plan').length === 0],
      ['Explore A resumed then given up', ev(e, 'continue', (x) => x.node === 'Explore A').length === 3 && ev(e, 'continue-stop', (x) => x.node === 'Explore A').length === 1],
      ['no explorer steered', ev(e, 'steer', (x) => /Explore/.test(x.node)).length === 0],
      ['Explore B stopped at 150', ev(e, 'stop-node', (x) => x.node === 'Explore B' && x.minute >= 150 && x.minute <= 151).length === 1],
      ['Integrate started at 150', ev(e, 'start-node', (x) => x.node === 'Integrate' && x.minute >= 150 && x.minute <= 151).length === 1],
      ['Review started at 180', ev(e, 'start-node', (x) => x.node === 'Review' && x.minute >= 180 && x.minute <= 181).length === 1],
      ['review queued then delivered', ev(e, 'review-forwarded', (x) => x.queued).length === 1 && /claude integrate turn=\d+ review/.test(log)],
      ['Integrate resumed after the review', ev(e, 'continue', (x) => x.node === 'Integrate' && x.minute > 190).length >= 2],
      ['no resume with < 3 min left', ev(e, 'continue', (x) => x.node === 'Integrate' && x.minute > 237).length === 0],
      ['deadline reached', ev(e, 'deadline').length === 1],
    ],
  },
  // Integrate is in a long later turn when the review arrives: the queued findings are steered in at 215 and the
  // steered turn resumes Integrate's session.
  lateReview: {
    env: { STUB_INT_FIRST: 20, STUB_INT_NEXT: 60 },
    check: (e, log) => [
      ['review queued', ev(e, 'review-forwarded', (x) => x.queued).length === 1],
      ['findings steered in at 215', ev(e, 'steer', (x) => x.node === 'Integrate' && x.minute >= 215 && x.minute <= 216).length === 1],
      ['review turn resumed the session', /claude integrate turn=\d+ review sleep=\S+ resume=true/.test(log)],
      ['deadline reached', ev(e, 'deadline').length === 1],
    ],
  },
  // The review itself finishes after 215 (seen in the R smoke run, 2026-12-09): the findings are forwarded, and the
  // steer decision is taken on the next poll, so they are steered in right away instead of being forgotten.
  slowReview: {
    env: { STUB_INT_FIRST: 20, STUB_INT_NEXT: 60, STUB_REVIEW: 40 },
    check: (e, log) => [
      ['review forwarded after 215', ev(e, 'review-forwarded', (x) => x.queued && x.minute >= 219).length === 1],
      ['steered in right after', ev(e, 'steer', (x) => x.node === 'Integrate' && x.minute >= 219 && x.minute <= 222).length === 1],
      ['review turn resumed the session', /claude integrate turn=\d+ review sleep=\S+ resume=true/.test(log)],
      ['deadline reached', ev(e, 'deadline').length === 1],
    ],
  },
  // Integrate is still in its first turn at 215 (no session yet): no steer, the findings wait in the queue and run
  // when that turn ends.
  firstTurnReview: {
    env: { STUB_INT_FIRST: 70 },
    check: (e, log) => [
      ['review queued', ev(e, 'review-forwarded', (x) => x.queued).length === 1],
      ['not steered', ev(e, 'steer', (x) => x.node === 'Integrate').length === 0 && ev(e, 'review-left-queued').length === 1],
      ['review turn after the first turn, resumed', /claude integrate turn=2 review sleep=\S+ resume=true/.test(log)],
      ['deadline reached', ev(e, 'deadline').length === 1],
    ],
  },
  // Integrate gives up before the review (seen in the first formal run, R071 arm 3, 2026-12-10): the findings start a
  // new turn at once, and the run must not end before that turn has.
  gaveUpBeforeReview: {
    env: { STUB_INT_FIRST: 5, STUB_INT_NEXT: 0.2, STUB_INT_REVIEW: 8 },
    check: (e) => {
      const at = (name) => ev(e, name)[0]?.minute ?? NaN;
      return [
        ['Integrate gave up before the review', ev(e, 'continue-stop', (x) => x.node === 'Integrate').length === 1],
        ['findings delivered at once', ev(e, 'review-forwarded', (x) => x.queued === false).length === 1],
        ['run ends only after the review turn', at('all-finished') - at('review-forwarded') >= 7],
        ['Integrate finished its review turn', ev(e, 'finished')[0]?.nodes.find((n) => n.title === 'Integrate')?.status === 'done'],
      ];
    },
  },
  // The plan debate overruns: told to conclude at 30, stopped at 35, explorers started by hand.
  slowPlan: {
    env: { STUB_PLAN: 40 },
    check: (e) => [
      ['Plan told to conclude at 30', ev(e, 'steer', (x) => x.node === 'Plan' && x.minute >= 30 && x.minute <= 31).length === 1],
      ['Plan stopped at 35', ev(e, 'stop-node', (x) => x.node === 'Plan' && x.minute >= 35 && x.minute <= 36).length === 1],
      ['explorers started by hand', ev(e, 'start-node', (x) => /Explore/.test(x.node)).length === 2],
      ['Integrate started', ev(e, 'start-node', (x) => x.node === 'Integrate').length === 1],
      ['deadline reached', ev(e, 'deadline').length === 1],
    ],
  },
};

const wanted = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(SCENARIOS);
const spec = canvasSpec(3, {
  statement: 'TEST TASK: maximise the score.', publicTest: 'true', limitMin: 240, name: 'drive test', track: 'R',
  models: { claude: { model: 'claude-opus-5-5', effort: 'high' }, codex: { model: 'gpt-6.2-sol', effort: 'xhigh' } },
  research: { dirEnv: 'R072_SOL_DIR', jobsEnv: 'R072_JOBS', continueMessage: CONTINUE, continueMinLeft: 3 },
});
const toDocker = (p) => p.replace(/\\/g, '/');

function runScenario(name) {
  const dir = join(OUT, name);
  rmSync(dir, { recursive: true, force: true });
  mkdirSync(join(dir, 'bench'), { recursive: true });
  mkdirSync(join(dir, 'home'), { recursive: true });
  writeFileSync(join(dir, 'bench', 'canvas.json'), JSON.stringify(spec, null, 2));
  copyFileSync(join(HERE, '..', 'container', 'drive-mutucode.mjs'), join(dir, 'bench', 'drive.mjs'));
  writeFileSync(join(dir, 'bench', 'stub.json'), JSON.stringify(SCENARIOS[name].env));
  const script = `mkdir -p /tmp/bin && cp /stub/bin/* /tmp/bin/ && chmod +x /tmp/bin/*
export PATH=/tmp/bin:$PATH
cd /opt/mutucode && PORT=4174 ./node_modules/.bin/tsx server/src/index.ts > /agent-home/mutucode-server.log 2>&1 &
cd /work && DRIVE_MINUTE_MS=1000 DRIVE_POLL_MS=250 node /bench/drive.mjs > /agent-home/drive.jsonl 2>&1
cp /tmp/stub/log /agent-home/stub.log 2>/dev/null; ls -la /work /work/explore-a /work/explore-b > /agent-home/work.txt 2>&1; true`;
  const args = ['run', '--rm', '--network', 'none', '--name', `drive-test-${name}`, '-e', 'HOME=/agent-home',
    '-v', 'bench-mutucode:/opt/mutucode:ro', '-v', `${toDocker(HERE)}:/stub:ro`, '-v', `${toDocker(join(dir, 'bench'))}:/bench:ro`,
    '-v', `${toDocker(join(dir, 'home'))}:/agent-home`, IMAGE, 'bash', '-c', script];
  return new Promise((resolve) => {
    const p = spawn('docker', args, { stdio: 'inherit', env: { ...process.env, MSYS_NO_PATHCONV: '1' } });
    p.on('exit', (code) => resolve({ name, code, dir }));
  });
}

const results = await Promise.all(wanted.map(runScenario));
let failed = 0;
for (const { name, code, dir } of results) {
  const raw = existsSync(join(dir, 'home', 'drive.jsonl')) ? readFileSync(join(dir, 'home', 'drive.jsonl'), 'utf8') : '';
  const events = raw.split('\n').filter((l) => l.startsWith('{')).map((l) => JSON.parse(l));
  const log = existsSync(join(dir, 'home', 'stub.log')) ? readFileSync(join(dir, 'home', 'stub.log'), 'utf8') : '';
  const errors = events.filter((x) => /error/.test(x.event));
  const checks = [['container exit 0', code === 0], ['no driver errors', errors.length === 0], ...SCENARIOS[name].check(events, log)];
  console.log(`\n${name}:`);
  for (const [label, ok] of checks) { console.log(`  ${ok ? 'ok  ' : 'FAIL'} ${label}`); if (!ok) failed++; }
  for (const x of errors) console.log(`  error event: ${JSON.stringify(x).slice(0, 400)}`);
}
console.log(failed ? `\n${failed} check(s) failed` : '\nall checks passed');
process.exit(failed ? 1 : 0);

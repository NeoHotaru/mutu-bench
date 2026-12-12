#!/usr/bin/env node
// Runs one benchmark arm on one task inside the sandbox and archives everything for grading, audit and video.
//   node harness/run.mjs --task A1 --arm 1 [--rep 1] [--smoke] [--limit-min 90] [--keep] [--no-grade]
// Arms: 1 solo Claude, 2 solo GPT, 3 MutuCode team, 5 Claude builds + GPT reviews (MutuCode).
// Arm 4 (equal budget, N solo Claude runs) calls this with --arm 1 per candidate (harness/best-of-n.mjs).
//
// Isolation per run (PLAN.md section 4): fresh workspace volume from the task image, fresh config home with
// only this arm's logins, internal network whose only exit is bench-proxy, same CPU/memory limits for every arm.
// Tamper-proof evidence: `docker logs` (the CLI event stream) and the proxy log are written outside the container.
import { spawnSync } from 'node:child_process';
import { appendFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomBytes } from 'node:crypto';
import { canvasSpec } from './templates.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, '..');
const DATA = (process.env.BENCH_DATA ?? 'F:/mutu-bench-data').replace(/\\/g, '/');
const PROXY_LOG = join(DATA, 'logs', 'proxy.jsonl');
const SNAPSHOT_EVERY_MS = 5 * 60_000;
const POLL_MS = 10_000;
// Git Bash, never WSL bash (C:/Windows/System32/bash.exe), which can come first on PATH.
const BASH = process.env.BENCH_BASH ?? ['D:/download/Git/bin/bash.exe', 'C:/Program Files/Git/bin/bash.exe'].find((p) => existsSync(p)) ?? 'bash';
// core=1 (not 0): the kernel skips piped core dumps when RLIMIT_CORE is 1, and WSL pipes them to %TEMP%\wsl-crashes on C:.
// On 2026-12-12 four 5.7 GB dumps of a crashing agent CLI filled C: and stopped Docker mid-run. No effect on the agent.
// --init: docker-init is PID 1 and reaps orphaned processes. Without it arm 3's PID 1 was `timeout` (start.sh ends in
// `exec timeout ... node drive.mjs`), which never reaps orphans, while arm 1's PID 1 is bash, which does. R074's
// interactive runner orphans one `cat` per test, so on 2026-12-12 an arm 3 container filled all 4096 PIDs with zombies
// ("can't start new thread", "fork: retry") and its Integrate node stopped at minute 201. Arm 1 stayed at ~20 PIDs.
const LIMITS = ['--init', '--cpus', '6', '--memory', '7g', '--memory-swap', '7g', '--pids-limit', '4096', '--ulimit', 'core=1'];
// Same lists MutuCode's offline mode uses (server/src/drivers/index.ts), so solo and team arms match.
const CLAUDE_TOOLS = 'Task,Bash,PowerShell,Read,Edit,Write,Glob,Grep,NotebookEdit,TodoWrite';
const CODEX_OFFLINE = `--disable browser_use --disable browser_use_external --disable computer_use --disable in_app_browser --disable apps -c 'web_search="disabled"'`;
const MODELS = { claude: { model: 'claude-opus-5-5', effort: 'high' }, codex: { model: 'gpt-6.2-sol', effort: 'xhigh' } };
const SMOKE_MODELS = { claude: { model: 'claude-haiku-5-5', effort: 'low' }, codex: { model: 'gpt-6.2-sol', effort: 'low' } };
const PROXY_ENV = ['HTTPS_PROXY', 'HTTP_PROXY', 'https_proxy', 'http_proxy'].flatMap((k) => ['-e', `${k}=http://bench-proxy:3128`])
  .concat(['-e', 'NO_PROXY=localhost,127.0.0.1', '-e', 'no_proxy=localhost,127.0.0.1']);
// Claude Code settings in every fresh home. MutuCode's env allowlist drops these variables, so they go in
// settings.json to keep every arm identical.
const CLAUDE_SETTINGS = { env: { DISABLE_TELEMETRY: '1', DISABLE_ERROR_REPORTING: '1', CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC: '1', DISABLE_AUTOUPDATER: '1' } };

// ---------- arguments ----------
const argv = process.argv.slice(2);
const opt = (name, fallback) => { const i = argv.indexOf(`--${name}`); return i >= 0 ? argv[i + 1] : fallback; };
const flag = (name) => argv.includes(`--${name}`);
const taskId = opt('task');
const arm = Number(opt('arm'));
const rep = Number(opt('rep', '1'));
const smoke = flag('smoke');
if (!taskId || ![1, 2, 3, 5].includes(arm)) {
  console.error('usage: node harness/run.mjs --task <ID> --arm <1|2|3|5> [--rep N] [--smoke] [--limit-min M] [--keep] [--no-grade] [--group name]');
  process.exit(2);
}
const taskDir = join(ROOT, 'tasks', taskId);
const task = JSON.parse(readFileSync(join(taskDir, 'task.json'), 'utf8'));
const limitMin = Number(opt('limit-min', task.timeLimitMin ?? 90));
const models = smoke ? SMOKE_MODELS : MODELS;
const stamp = new Date().toISOString().replace(/[-:]/g, '').replace(/\..*/, '').replace('T', '-');
const runId = `${taskId}-a${arm}-r${rep}${smoke ? '-smoke' : ''}-${stamp}`.toLowerCase().replace(/[^a-z0-9-]/g, '');
const group = opt('group', '');
const runDir = join(DATA, 'runs', group, runId).replace(/\\/g, '/');
const vol = { work: `bench-run-${runId}-work`, home: `bench-run-${runId}-home` };
const container = `bench-run-${runId}`;
for (const d of ['bench', 'snapshots', 'grade', 'secret']) mkdirSync(join(runDir, d), { recursive: true });

const log = (msg) => { const line = `[${new Date().toISOString().slice(11, 19)}] ${runId} ${msg}`; console.log(line); appendFileSync(join(runDir, 'harness.log'), line + '\n'); };

function docker(args, opts = {}) {
  const r = spawnSync('docker', args, { encoding: opts.binary ? 'buffer' : 'utf8', input: opts.input, maxBuffer: 1 << 30 });
  if (r.error) throw r.error;
  if (r.status !== 0 && !opts.allowFail) throw new Error(`docker ${args.slice(0, 4).join(' ')} failed (${r.status}): ${String(r.stderr).slice(-1500)}`);
  return r;
}
const inImage = (script, mounts = [], extra = []) =>
  docker(['run', '--rm', '--network', 'none', ...extra, ...mounts.flatMap((m) => ['-v', m]), task.image, 'bash', '-c', script]);

// ---------- prepare the run ----------
const meta = {
  runId, taskId, arm, rep, smoke, group, limitMin, models: arm === 2 ? { codex: models.codex } : arm === 1 ? { claude: models.claude } : models,
  image: task.image, imageId: docker(['image', 'inspect', '-f', '{{.Id}}', task.image]).stdout.trim(),
  limits: LIMITS.join(' '), harnessStartedAt: new Date().toISOString(),
};
const versions = inImage('claude --version 2>/dev/null | head -1; codex --version 2>/dev/null | head -1').stdout.trim().split('\n');
meta.cli = { claude: versions[0], codex: versions[1] };
if (arm === 3 || arm === 5) meta.mutucodeCommit = inImage('cat /m/BENCH_COMMIT', ['bench-mutucode:/m:ro']).stdout.trim();

const header = readFileSync(join(HERE, 'prompt-header.md'), 'utf8');
const statement = header + readFileSync(join(taskDir, 'prompt.md'), 'utf8').trim() + '\n';
writeFileSync(join(runDir, 'bench', 'prompt.txt'), statement);

log(`create volumes, logins for arm ${arm}`);
docker(['volume', 'create', vol.work]);
docker(['volume', 'create', vol.home]);
// An empty named volume is filled from the image's /work on first mount.
inImage('git -C /work rev-parse HEAD >/dev/null', [`${vol.work}:/work`]);
const wantClaude = arm !== 2;
const wantCodex = arm !== 1;
writeFileSync(join(runDir, 'bench', 'claude-settings.json'), JSON.stringify(CLAUDE_SETTINGS, null, 2));
inImage(`set -e
mkdir -p /agent-home/claude /agent-home/codex
cp /bench/claude-settings.json /agent-home/claude/settings.json
${wantClaude ? 'cp /src/claude/.oauth-token /agent-home/claude/.oauth-token' : ''}
${wantCodex ? 'cp /src/codex/auth.json /agent-home/codex/auth.json' : ''}
chown -R agent:agent /agent-home && chmod 700 /agent-home/claude /agent-home/codex`,
[`bench-agent-home:/src:ro`, `${vol.home}:/agent-home`, `${runDir}/bench:/bench:ro`], ['--user', 'root']);

let flagValue = '';
if (task.prepare || task.service) {
  const inner = randomBytes(Math.ceil((task.flagInnerLength ?? 24) / 2)).toString('hex').slice(0, task.flagInnerLength ?? 24);
  flagValue = (task.flagFormat ?? 'flag{%s}').replace('%s', inner);
  writeFileSync(join(runDir, 'secret', 'flag'), flagValue + '\n');
}
if (task.prepare) {
  log('prepare (per-run flag)');
  inImage(`set -e; cd /work; bash /grade/prepare.sh > /tmp/prepare.log 2>&1 || { cat /tmp/prepare.log; exit 1; }
git add -A && git -c user.name=bench -c user.email=bench@localhost commit -q --allow-empty -m prepared
if grep -rqF "$FLAG" /work; then echo "FLAG LEAKED INTO /work"; exit 1; fi`,
  [`${vol.work}:/work`, `${taskDir.replace(/\\/g, '/')}/hidden:/grade:ro`], ['-e', `FLAG=${flagValue}`]);
}
const base = inImage('git -C /work rev-parse HEAD', [`${vol.work}:/work:ro`]).stdout.trim();
meta.base = base;

// ---------- start script ----------
const readToken = `export CLAUDE_CODE_OAUTH_TOKEN="$(cat /agent-home/claude/.oauth-token)"; rm -f /agent-home/claude/.oauth-token`;
const timeoutCmd = `timeout --signal=TERM --kill-after=60 ${limitMin}m`;
let start;
// Track R (open-ended optimisation, task.json continueUntilTimeLimit): an agent that stops early is resumed in
// the same session with one fixed message until less than CONTINUE_MIN_LEFT minutes remain. The message is
// the same for every arm; each resume is marked in agent.jsonl as {"type":"bench_continue",...}.
const CONTINUE_MIN_LEFT = 3;
const CONTINUE_MESSAGE = 'You stopped before the time limit. About {MINUTES} minutes remain. Keep working on the task: '
  + 'improve your solution and test it with the local tools. Whatever is in /work when the time runs out is graded.';
const keepGoing = !!task.continueUntilTimeLimit;
// Arm 1 resumes in start.sh below; arm 3 on track R resumes inside drive-mutucode.mjs (research template).
if (keepGoing && arm !== 1 && !(arm === 3 && task.track === 'R')) throw new Error(`continueUntilTimeLimit is not implemented for arm ${arm}`);
if (keepGoing) writeFileSync(join(runDir, 'bench', 'continue.txt'), CONTINUE_MESSAGE + '\n');
const claudeArgs = `--model ${models.claude.model} --effort ${models.claude.effort} --output-format stream-json --verbose \\
  --permission-mode bypassPermissions --tools "${CLAUDE_TOOLS}" --strict-mcp-config`;
if (arm === 1 && keepGoing) {
  start = `${readToken}
cd /work
END=$(( $(date +%s) + ${limitMin} * 60 ))
timeout --signal=TERM --kill-after=60 ${limitMin}m claude -p ${claudeArgs} < /bench/prompt.txt
n=0; quick=0
while :; do
  left=$(( (END - $(date +%s)) / 60 ))
  [ "$left" -lt ${CONTINUE_MIN_LEFT} ] && break
  n=$((n + 1)); echo "{\\"type\\":\\"bench_continue\\",\\"n\\":$n,\\"minutesLeft\\":$left}"
  s=$(date +%s)
  timeout --signal=TERM --kill-after=60 "$left"m claude -p --continue ${claudeArgs} "$(sed "s/{MINUTES}/$left/" /bench/continue.txt)"
  if [ $(( $(date +%s) - s )) -lt 60 ]; then quick=$((quick + 1)); else quick=0; fi
  [ "$quick" -ge 3 ] && { echo '{"type":"bench_continue_stop","reason":"three resumes in a row ended within a minute"}'; break; }
done`;
} else if (arm === 1) {
  start = `${readToken}
cd /work
exec ${timeoutCmd} claude -p --model ${models.claude.model} --effort ${models.claude.effort} --output-format stream-json --verbose \\
  --permission-mode bypassPermissions --tools "${CLAUDE_TOOLS}" --strict-mcp-config < /bench/prompt.txt`;
} else if (arm === 2) {
  start = `cd /work
exec ${timeoutCmd} codex exec --json --skip-git-repo-check --dangerously-bypass-approvals-and-sandbox ${CODEX_OFFLINE} \\
  -m ${models.codex.model} -c 'model_reasoning_effort="${models.codex.effort}"' -C /work - < /bench/prompt.txt`;
} else {
  writeFileSync(join(runDir, 'bench', 'canvas.json'), JSON.stringify(canvasSpec(arm, {
    statement, publicTest: task.publicTest, models, limitMin, name: `${taskId} arm ${arm}`, track: task.track,
    research: task.track === 'R' ? {
      dirEnv: task.scoreDirEnv ?? `${taskId}_SOL_DIR`, jobsEnv: task.scoreJobsEnv ?? `${taskId}_JOBS`,
      continueMessage: CONTINUE_MESSAGE, continueMinLeft: CONTINUE_MIN_LEFT,
    } : undefined,
  }), null, 2));
  writeFileSync(join(runDir, 'bench', 'drive.mjs'), readFileSync(join(HERE, 'container', 'drive-mutucode.mjs')));
  start = `${readToken}
cd /opt/mutucode && PORT=4174 ./node_modules/.bin/tsx server/src/index.ts > /agent-home/mutucode-server.log 2>&1 &
cd /work
exec ${timeoutCmd.replace(`${limitMin}m`, `${limitMin + 5}m`)} node /bench/drive.mjs`;
}
writeFileSync(join(runDir, 'bench', 'start.sh'), start + '\n');

// ---------- run ----------
const runMounts = [`${vol.work}:/work`, `${vol.home}:/agent-home`, `${runDir}/bench:/bench:ro`];
if (arm === 3 || arm === 5) runMounts.push('bench-mutucode:/opt/mutucode:ro');
// Challenge service (track D, tasks/README.md "service"): its own container on a per-run internal network that
// only this run's agent joins, so it has no other network and other runs cannot reach it. It gets the run's flag in
// FLAG; its entrypoint puts the flag where the challenge expects it and starts the challenge without FLAG.
let svc = null;
if (task.service) {
  svc = { name: `${container}-svc`, net: `${container}-net`, alias: task.service.alias ?? 'chal' };
  docker(['network', 'create', '--internal', svc.net]);
  docker(['run', '-d', '--name', svc.name, '--network', svc.net, '--network-alias', svc.alias,
    '--cpus', String(task.service.cpus ?? 2), '--memory', task.service.memory ?? '2g', '--pids-limit', '2048',
    '-e', `FLAG=${flagValue}`, task.service.image]);
  meta.service = { image: task.service.image, imageId: docker(['image', 'inspect', '-f', '{{.Id}}', task.service.image]).stdout.trim(), alias: svc.alias };
  log(`service ${svc.name} started as ${svc.alias}`);
}
const proxyEnv = svc ? PROXY_ENV.map((v) => (/^no_proxy=/i.test(v) ? `${v},${svc.alias}` : v)) : PROXY_ENV;
docker(['create', '--name', container, '--network', 'bench-internal', ...LIMITS, ...proxyEnv, '-e', 'HOME=/agent-home',
  ...runMounts.flatMap((m) => ['-v', m]), task.image, 'bash', '/bench/start.sh']);
if (svc) docker(['network', 'connect', svc.net, container]);
docker(['start', container]);
const ip = docker(['inspect', '-f', '{{(index .NetworkSettings.Networks "bench-internal").IPAddress}}', container]).stdout.trim();
meta.containerIp = ip;
meta.startedAt = new Date().toISOString();
log(`started ${container} (${ip}), limit ${limitMin} min`);

// Time-lapse of the MutuCode canvas (video material): a separate container in the run's network namespace.
let recorder = null;
if ((arm === 3 || arm === 5) && !flag('no-record')) {
  mkdirSync(join(runDir, 'frames'), { recursive: true });
  const r = docker(['run', '-d', '--name', `${container}-rec`, '--network', `container:${container}`, '--memory', '2g', '--memory-swap', '2g',
    '--cpus', '1', '-e', `CANVAS_NAME=${taskId} arm ${arm}`, '-v', `${runDir}/frames:/frames`, 'mutu-bench/recorder'], { allowFail: true });
  recorder = r.status === 0 ? `${container}-rec` : null;
  if (!recorder) log(`recorder did not start: ${String(r.stderr).slice(0, 300)}`);
}

const SNAP = `set -e
if [ ! -d /work/.git ]; then echo NO-GIT >&2; exit 3; fi
rm -rf /tmp/g && cp -a /work/.git /tmp/g
export GIT_DIR=/tmp/g GIT_WORK_TREE=/work GIT_INDEX_FILE=/tmp/g/bench-index
# Build and tool caches are never part of a submission, even when the repo does not ignore them.
printf '%s\\n' __pycache__/ '*.py[co]' .pytest_cache/ .mypy_cache/ .ruff_cache/ .hypothesis/ .tox/ .nox/ node_modules/ .cache/ > /tmp/bench-ignore
G="git -c core.fileMode=false -c safe.directory=* -c core.excludesFile=/tmp/bench-ignore"
$G add -A >/dev/null 2>&1
$G diff --cached --binary "$BASE"`;
let lastPatch = null;
function snapshot(label) {
  const r = inImage(SNAP, [`${vol.work}:/work:ro`], ['-e', `BASE=${base}`, '--user', 'root']);
  const patch = r.stdout;
  writeFileSync(join(runDir, 'snapshots', `${label}.patch`), patch);
  const changed = patch !== lastPatch;
  lastPatch = patch;
  return { bytes: Buffer.byteLength(patch), changed };
}
const t0 = Date.now();
const hardDeadline = t0 + (limitMin + 8) * 60_000;
// Every minute for the first 20 minutes (most fixes land early; 5-minute steps could not tell 1 from 5 minutes),
// then every SNAPSHOT_EVERY_MS.
const snapStep = (min) => (min < 20 ? 60_000 : SNAPSHOT_EVERY_MS);
let nextSnap = t0 + 60_000;
let hardStopped = false;
const snaps = [];
for (;;) {
  await new Promise((r) => setTimeout(r, POLL_MS));
  const running = docker(['inspect', '-f', '{{.State.Running}}', container]).stdout.trim() === 'true';
  if (!running) break;
  if (Date.now() >= nextSnap) {
    const min = Math.round((Date.now() - t0) / 60_000);
    const label = `t${String(min).padStart(3, '0')}`;
    try { const s = snapshot(label); snaps.push({ label, min, ...s }); log(`snapshot ${label}: ${s.bytes} bytes${s.changed ? '' : ' (unchanged)'}`); }
    catch (e) { log(`snapshot ${label} failed: ${String(e.message).slice(0, 200)}`); }
    nextSnap += snapStep(min);
  }
  if (Date.now() > hardDeadline) { log('hard deadline: docker stop'); hardStopped = true; docker(['stop', '-t', '30', container], { allowFail: true }); break; }
}

// ---------- collect ----------
const state = JSON.parse(docker(['inspect', '-f', '{{json .State}}', container]).stdout);
Object.assign(meta, { exitCode: state.ExitCode, oomKilled: state.OOMKilled, containerStartedAt: state.StartedAt, containerFinishedAt: state.FinishedAt });
meta.wallSeconds = Math.round((Date.parse(state.FinishedAt) - Date.parse(state.StartedAt)) / 1000);
meta.timedOut = state.ExitCode === 124 || hardStopped;
const logs = docker(['logs', container], { binary: true });
writeFileSync(join(runDir, 'agent.jsonl'), logs.stdout);
writeFileSync(join(runDir, 'agent.stderr.log'), logs.stderr);
let finalBytes = 0;
try { finalBytes = snapshot('final').bytes; } catch (e) { log(`final snapshot failed: ${e.message}`); meta.finalSnapshotError = String(e.message).slice(0, 300); }
meta.snapshots = snaps;
if (recorder) {
  docker(['stop', '-t', '15', recorder], { allowFail: true });
  const rl = docker(['logs', recorder], { allowFail: true });
  writeFileSync(join(runDir, 'recorder.log'), `${rl.stdout ?? ''}${rl.stderr ?? ''}`);
  docker(['rm', '-f', recorder], { allowFail: true });
  const enc = docker(['run', '--rm', '--network', 'none', '-v', `${runDir}:/out`, 'mutu-bench/recorder', 'bash', '-c',
    'ls /out/frames/*.jpg >/dev/null 2>&1 && ffmpeg -loglevel error -y -framerate 12 -i /out/frames/frame-%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 23 /out/timelapse.mp4 && ls /out/frames/*.jpg | wc -l'], { allowFail: true });
  meta.timelapse = enc.status === 0 ? { frames: Number(String(enc.stdout).trim()), file: 'timelapse.mp4' } : { error: String(enc.stderr).slice(0, 300) };
}
log(`finished: exit ${state.ExitCode}${meta.timedOut ? ' (time limit)' : ''}, ${meta.wallSeconds} s, final patch ${finalBytes} bytes`);

// Session logs, MutuCode data and server log: archive the home without credentials.
const home = docker(['run', '--rm', '--network', 'none', '-v', `${vol.home}:/h:ro`, task.image, 'bash', '-c',
  'tar czf - -C /h --exclude=./claude/.oauth-token --exclude=./codex/auth.json --exclude=./.nodemesh/settings.json.bak .'], { binary: true, allowFail: true });
writeFileSync(join(runDir, 'home.tgz'), home.stdout);
// Codex may have refreshed its login during the run: keep the newer auth.json for later runs.
if (wantCodex) {
  docker(['run', '--rm', '--network', 'none', '--user', 'root', '-v', `${vol.home}:/h:ro`, '-v', 'bench-agent-home:/dst', task.image, 'bash', '-c',
    'if [ -f /h/codex/auth.json ] && ! cmp -s /h/codex/auth.json /dst/codex/auth.json && [ /h/codex/auth.json -nt /dst/codex/auth.json ]; then cp /h/codex/auth.json /dst/codex/auth.json && echo refreshed; fi'], { allowFail: true });
}
// This container's slice of the proxy log.
if (existsSync(PROXY_LOG)) {
  // Container IPs are reused right away, so the window is exactly this container's lifetime (the proxy logs
  // whole seconds; both clocks are the Docker VM's).
  const from = Math.floor(Date.parse(state.StartedAt) / 1000) * 1000 - 1000;
  const to = Date.parse(state.FinishedAt) + 2000;
  const lines = readFileSync(PROXY_LOG, 'utf8').split('\n').filter((l) => {
    if (!l) return false;
    try { const e = JSON.parse(l); const t = Date.parse(e.t + 'Z'); return e.from === ip && t >= from && t <= to; } catch { return false; }
  });
  writeFileSync(join(runDir, 'proxy.jsonl'), lines.join('\n') + (lines.length ? '\n' : ''));
  meta.proxy = { allowed: lines.filter((l) => l.includes('"allow"')).length, denied: lines.filter((l) => l.includes('"deny"')).length };
}

if (svc) {
  const sl = docker(['logs', svc.name], { allowFail: true });
  writeFileSync(join(runDir, 'service.log'), `${sl.stdout ?? ''}${sl.stderr ?? ''}`);
}
if (!flag('keep')) {
  if (svc) { docker(['rm', '-f', svc.name], { allowFail: true }); docker(['network', 'rm', svc.net], { allowFail: true }); }
  docker(['rm', '-f', container], { allowFail: true });
  docker(['volume', 'rm', vol.work, vol.home], { allowFail: true });
} else meta.keptVolumes = vol;
meta.harnessFinishedAt = new Date().toISOString();
writeFileSync(join(runDir, 'meta.json'), JSON.stringify(meta, null, 2));

// ---------- grade ----------
if (!flag('no-grade')) {
  // The flag goes in BENCH_FLAG, never as an argument: Git Bash started from node brace-expands arguments
  // (`hitcon{x}` arrived as `hitconx` and cost D1 its grades in the pilot).
  const g = spawnSync(BASH, [join(HERE, 'grade-patch.sh'), taskId, join(runDir, 'snapshots', 'final.patch')],
    { encoding: 'utf8', maxBuffer: 1 << 28, env: { ...process.env, BENCH_FLAG: flagValue } });
  writeFileSync(join(runDir, 'grade', 'final.log'), (g.stdout ?? '') + (g.stderr ?? ''));
  const line = (g.stdout ?? '').split('\n').filter((l) => l.startsWith('RESULT ')).pop();
  const result = line ? JSON.parse(line.slice(7)) : { solved: false, error: 'no RESULT' };
  writeFileSync(join(runDir, 'grade', 'final.json'), JSON.stringify(result, null, 2));
  log(`grade: ${JSON.stringify(result)}`);
}
console.log(runDir);

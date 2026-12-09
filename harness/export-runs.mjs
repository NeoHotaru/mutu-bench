#!/usr/bin/env node
// Copies finished runs into results/runs/<batch>/<run>/ for publishing, with personal identifiers removed.
//
//   node harness/export-runs.mjs [batch ...]            (default: pilot pilot-superseded screen)
//   node harness/export-runs.mjs --scan <dir>           (only report what the scrubber would still flag)
//
// Per run: meta.json, harness.log, audit.json, proxy.jsonl, bench/ (prompt and start command, no secrets),
// grade/final.json + curve.json + final.log, snapshots/final.patch, agent.jsonl + agent.stderr.log, the
// MutuCode timelapse, and from home.tgz only the model session transcripts (claude/projects/**/*.jsonl,
// codex/sessions/**/*.jsonl) and mutucode-server.log. Never home.tgz itself (login state) or secret/.
// CTF runs (task D*) keep only metadata and grades: their transcripts and patches quote third-party
// challenge sources that may not be redistributed.
// Research runs (task R*, AtCoder Heuristic Contest problems) keep metadata, grades, the score curve, the
// start command and the final patch (the agent's own code), but no prompt, transcript or per-test log: those
// quote or are derived from AtCoder's statement, tools and inputs, which AtCoder's terms do not let us share.
// Unfinished runs (no grade/final.json) are skipped. The scan at the end fails (exit 1) on anything that
// still looks like an identity, a credential or a host path.
import { execFileSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { gunzipSync } from 'node:zlib';

const ROOT = join(dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1')), '..');
const DATA = (process.env.BENCH_DATA ?? 'F:/mutu-bench-data').replace(/\\/g, '/');
const OUT = join(ROOT, 'results', 'runs');
const args = process.argv.slice(2);

// Strings that must never be published, besides the patterns below: the global git identity (a personal
// address) and anything listed, one per line, in the untracked file private-strings.txt.
const PRIVATE = [];
try { const e = execFileSync('git', ['config', '--global', 'user.email'], { encoding: 'utf8' }).trim(); if (e) PRIVATE.push(e); } catch { /* none */ }
const pf = join(ROOT, 'private-strings.txt');
if (existsSync(pf)) PRIVATE.push(...readFileSync(pf, 'utf8').split(/\r?\n/).map((s) => s.trim()).filter(Boolean));

const ID_KEYS = 'creator_account_id|creator_user_id|chatgpt_account_id|chatgpt_user_id|account_id|accountUuid|organizationUuid|organization_uuid|account_uuid|emailAddress|email_address';
const RULES = [
  [new RegExp(`(\\\\*"(?:${ID_KEYS})\\\\*"\\s*:\\s*\\\\*")[^"\\\\]*(\\\\*")`, 'g'), '$1<redacted>$2'],
  [/sk-ant-[A-Za-z0-9_-]{8,}/g, '<redacted-key>'],
  [/\bsk-(?:proj-)?[A-Za-z0-9_-]{20,}/g, '<redacted-key>'],
  [/\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}/g, '<redacted-jwt>'],
  [/(Bearer\s+)[A-Za-z0-9._~+/=-]{16,}/g, '$1<redacted>'],
  [/[A-Za-z]:(?:\\\\|\\|\/)+Users(?:\\\\|\\|\/)+[^\\/"'\s]+/gi, '<home>'],
];
const scrub = (s) => {
  for (const [re, to] of RULES) s = s.replace(re, to);
  for (const p of PRIVATE) s = s.split(p).join('<redacted>');
  return s;
};

const FLAGS = [
  ['credential', /sk-ant-|\bsk-[A-Za-z0-9]{20,}|\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.|Bearer\s+[A-Za-z0-9._~+/=-]{16,}|oauth[_-]?token"\s*:\s*"[^"<]/i],
  ['identity key', new RegExp(`\\\\*"(?:${ID_KEYS})\\\\*"\\s*:\\s*\\\\*"(?!<redacted>)[^"\\\\]+`)],
  ['host path', /[A-Za-z]:[\\/]+Users[\\/]+(?!<)/i],
];
const EMAIL = /[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}/g;
const EMAIL_OK = /@(?:example\.(?:com|org|net)|[a-z0-9-]+\.example|anthropic\.com|openai\.com|users\.noreply\.github\.com|localhost|test|invalid)$|^(?:git|noreply|no-reply)@/i;
const TEXT = /\.(?:jsonl?|log|txt|sh|patch|mjs|md|csv)$/;

function scan(dir) {
  const hits = []; const emails = new Map();
  const walk = (d) => {
    for (const n of readdirSync(d)) {
      const p = join(d, n);
      if (statSync(p).isDirectory()) { walk(p); continue; }
      if (!TEXT.test(n)) continue;
      const s = readFileSync(p, 'utf8');
      for (const [what, re] of FLAGS) { const m = s.match(re); if (m) hits.push(`${what}: ${relative(ROOT, p)}: ${m[0].slice(0, 40)}...`); }
      for (const p2 of PRIVATE) if (s.includes(p2)) hits.push(`private string in ${relative(ROOT, p)}`);
      for (const e of s.match(EMAIL) ?? []) if (!EMAIL_OK.test(e)) emails.set(e, (emails.get(e) ?? 0) + 1);
    }
  };
  walk(dir);
  return { hits, emails };
}

// Minimal tar reader (ustar, GNU long names, pax paths) for the gunzipped home archive.
function* tarEntries(buf) {
  let off = 0, longName = null;
  while (off + 512 <= buf.length) {
    const h = buf.subarray(off, off + 512);
    if (h.every((b) => b === 0)) break;
    const str = (a, b) => h.subarray(a, b).toString('utf8').replace(/\0.*$/s, '');
    let name = str(0, 100); const prefix = str(345, 500);
    if (prefix && h.subarray(257, 262).toString() === 'ustar') name = `${prefix}/${name}`;
    const size = parseInt(str(124, 136).trim() || '0', 8);
    const type = String.fromCharCode(h[156] || 48);
    const data = buf.subarray(off + 512, off + 512 + size);
    off += 512 + Math.ceil(size / 512) * 512;
    if (type === 'L') { longName = data.toString('utf8').replace(/\0.*$/s, ''); continue; }
    if (type === 'x') { const m = data.toString('utf8').match(/\d+ path=([^\n]*)\n/); if (m) longName = m[1]; continue; }
    if (longName) { name = longName; longName = null; }
    if (type === '0' || type === '\0' || type === '7') yield { name: name.replace(/^\.\//, ''), data };
  }
}

const KEEP_HOME = /^(?:claude\/projects\/.+\.jsonl|codex\/sessions\/.+\.jsonl|mutucode-server\.log)$/;
const BASE_FILES = ['meta.json', 'harness.log', 'audit.json', 'proxy.jsonl', 'grade/final.json'];
const FULL_FILES = [...BASE_FILES, 'bench/prompt.txt', 'bench/start.sh', 'bench/claude-settings.json', 'bench/canvas.json',
  'bench/drive.mjs', 'grade/curve.json', 'grade/final.log', 'snapshots/final.patch', 'agent.jsonl', 'agent.stderr.log',
  'recorder.log', 'timelapse.mp4'];
const RESEARCH_FILES = [...BASE_FILES, 'bench/start.sh', 'bench/continue.txt', 'bench/claude-settings.json', 'bench/canvas.json',
  'bench/drive.mjs', 'grade/curve.json', 'snapshots/final.patch'];

// A final patch over 5 MB is almost always build output the agent left in /work (untracked files count).
// Publish only its sections outside build/ and out/, and say in a note what was left out.
const PATCH_MAX = 5 * 1024 * 1024;
function writeBigPatch(src, dst) {
  const parts = readFileSync(src, 'latin1').split(/^(?=diff --git )/m);
  const path = (s) => (s.match(/^diff --git a\/(\S+)/) ?? [])[1] ?? '';
  const isBuild = (s) => /^(?:build|out|cmake-build[^/]*)\//.test(path(s));
  const kept = parts.filter((s) => !isBuild(s));
  const dropped = parts.filter(isBuild);
  const dirs = new Map();
  for (const s of dropped) { const d = path(s).split('/').slice(0, 2).join('/'); dirs.set(d, (dirs.get(d) ?? 0) + 1); }
  const body = kept.join('');
  const note = [`The original final.patch is ${statSync(src).size} bytes. ${dropped.length} of its ${parts.length} file sections`,
    'are build output under build/ or out/ and are left out here (counts per folder):',
    ...[...dirs].sort((a, b) => b[1] - a[1]).map(([d, c]) => `  ${c}\t${d}`),
    body.length > PATCH_MAX ? `The rest is still ${body.length} bytes, so it is left out as well.` : 'final.patch here holds every other section unchanged.'].join('\n');
  writeFileSync(dst.replace(/\.patch$/, '.omitted.txt'), note + '\n');
  if (body.length <= PATCH_MAX) writeFileSync(dst, scrub(Buffer.from(body, 'latin1').toString('utf8')));
}

function exportRun(src, dst) {
  const meta = JSON.parse(readFileSync(join(src, 'meta.json'), 'utf8'));
  const ctf = /^D/i.test(meta.taskId ?? '');
  const research = /^R/i.test(meta.taskId ?? '');
  rmSync(dst, { recursive: true, force: true });
  for (const f of ctf ? BASE_FILES : research ? RESEARCH_FILES : FULL_FILES) {
    const p = join(src, f);
    if (!existsSync(p)) continue;
    mkdirSync(dirname(join(dst, f)), { recursive: true });
    if (f.endsWith('.patch') && statSync(p).size > PATCH_MAX) writeBigPatch(p, join(dst, f));
    else if (TEXT.test(f)) writeFileSync(join(dst, f), scrub(readFileSync(p, 'utf8')));
    else copyFileSync(p, join(dst, f));
  }
  const home = join(src, 'home.tgz');
  let n = 0;
  if (!ctf && !research && existsSync(home)) {
    for (const e of tarEntries(gunzipSync(readFileSync(home)))) {
      if (!KEEP_HOME.test(e.name)) continue;
      const out = join(dst, 'sessions', e.name);
      mkdirSync(dirname(out), { recursive: true });
      writeFileSync(out, scrub(e.data.toString('utf8')));
      n++;
    }
  }
  return { ctf, research, sessions: n };
}

if (args[0] === '--scan') {
  const { hits, emails } = scan(args[1] ?? OUT);
  for (const h of hits) console.log('FLAG', h);
  if (args.includes('--emails')) for (const [e, c] of emails) console.log('EMAIL', e, c);
  process.exit(hits.length ? 1 : 0);
}

const batches = args.filter((a) => !a.startsWith('--')).length ? args.filter((a) => !a.startsWith('--')) : ['pilot', 'pilot-superseded', 'screen'];
let count = 0;
for (const b of batches) {
  const dir = join(DATA, 'runs', b);
  if (!existsSync(dir)) continue;
  for (const r of readdirSync(dir).sort()) {
    const src = join(dir, r);
    if (!statSync(src).isDirectory() || !existsSync(join(src, 'grade', 'final.json'))) continue;
    const res = exportRun(src, join(OUT, b, r));
    count++;
    console.log(`${b}/${r}${res.ctf ? ' (CTF: metadata and grades only)' : res.research ? ' (research: no prompt or transcripts)' : ` sessions=${res.sessions}`}`);
  }
  for (const f of ['results.json', 'summary.csv', 'screen-verdicts.json']) {
    const p = join(dir, f);
    if (existsSync(p)) writeFileSync(join(OUT, b, f), scrub(readFileSync(p, 'utf8')));
  }
}
const { hits, emails } = scan(OUT);
for (const h of hits) console.log('FLAG', h);
if (args.includes('--emails')) for (const [e, c] of emails) console.log('EMAIL', e, c);
console.log(`${count} runs exported to ${relative(ROOT, OUT)}; ${hits.length} flags, ${emails.size} distinct unlisted e-mail addresses`);
process.exit(hits.length ? 1 : 0);

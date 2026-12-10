#!/usr/bin/env node
// Collects every run under the given folders into results.json and summary.csv (one row per run):
// task, arm, outcome, time to solve, wall time, tokens and Claude cost per provider, reworks, audit verdict.
//   node harness/report.mjs <folder> [--out <dir>]
import { existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { join } from 'node:path';

const args = process.argv.slice(2);
const outIdx = args.indexOf('--out');
const outDir = outIdx >= 0 ? args[outIdx + 1] : args[0];
const roots = args.filter((a, i) => !a.startsWith('--') && (outIdx < 0 || i !== outIdx + 1));
const readJson = (f) => (existsSync(f) ? JSON.parse(readFileSync(f, 'utf8')) : null);

/** Yields [name, Buffer] for every regular file in a .tgz (GNU long names supported). */
function* tgzEntries(file) {
  if (!existsSync(file)) return;
  const buf = gunzipSync(readFileSync(file));
  let longName = null;
  for (let off = 0; off + 512 <= buf.length;) {
    const h = buf.subarray(off, off + 512);
    if (h.every((b) => b === 0)) break;
    let name = h.subarray(0, 100).toString('utf8').replace(/\0.*$/s, '');
    const prefix = h.subarray(345, 500).toString('utf8').replace(/\0.*$/s, '');
    if (prefix) name = `${prefix}/${name}`;
    const size = parseInt(h.subarray(124, 136).toString('utf8').replace(/\0.*$/s, '').trim() || '0', 8);
    const type = String.fromCharCode(h[156] || 48);
    const data = buf.subarray(off + 512, off + 512 + size);
    if (type === 'L') longName = data.toString('utf8').replace(/\0.*$/s, '');
    else {
      if (longName) { name = longName; longName = null; }
      if (type === '0' || type === '\0') yield [name.replace(/^\.\//, ''), data];
    }
    off += 512 + Math.ceil(size / 512) * 512;
  }
}
function fileFromTgz(file, wanted) {
  for (const [name, data] of tgzEntries(file)) if (name === wanted) return data.toString('utf8');
  return null;
}

const zero = () => ({ input: 0, cachedInput: 0, cacheWrite: 0, output: 0, costUsd: 0 });
// API-equivalent cost of Codex tokens at gpt-6.2-sol standard prices per 1M tokens (input $2, cached input $0.10,
// output $10; developers.openai.com/api/docs/models/gpt-6.2-sol, read 2026-12-08). Codex's input count includes
// the cached part. Claude Code reports its own API-equivalent cost (total_cost_usd).
const codexCost = (c) => Math.round((((c.input - c.cachedInput) * 2 + c.cachedInput * 0.1 + c.output * 10) / 1e6) * 10000) / 10000;

// Transcript cost (track R, PLAN decision 14 addendum 2026-12-09): every model call recorded in the session files,
// including a turn that was stopped before it finished. MutuCode records a node's usage only for completed turns,
// and Claude Code's result events miss a turn cut off by the deadline, so the R smoke run showed most of arm 3's
// usage missing from both. Claude: assistant messages in claude/projects/**/*.jsonl, one per message id (Claude
// Code writes an entry per content block, each with the message's usage; the last one is kept). Prices per 1M
// tokens fitted to Claude Code's own total_cost_usd for claude-opus-5-5 on the R072 probe (19 result events, exact
// to the cent): input $4, output $20, 1-hour cache write $8, cache read $0.20; a 5-minute cache write (not seen so
// far) at 1.25 x input. Codex: the last total_token_usage of each rollout file (output includes reasoning) at the
// gpt-6.2-sol prices above.
const CLAUDE_PRICE = { input: 4, output: 20, cacheWrite1h: 8, cacheWrite5m: 5, cacheRead: 0.2 };
function transcriptCost(runDir) {
  const c = { input: 0, cacheWrite5m: 0, cacheWrite1h: 0, cacheRead: 0, output: 0 };
  const x = { input: 0, cachedInput: 0, output: 0 };
  const models = new Set();
  for (const [name, data] of tgzEntries(join(runDir, 'home.tgz'))) {
    if (/^claude\/projects\/.+\.jsonl$/.test(name)) {
      const byId = new Map();
      for (const line of data.toString('utf8').split('\n')) {
        if (!line.includes('"usage"')) continue;
        let e; try { e = JSON.parse(line); } catch { continue; }
        if (e.type === 'assistant' && e.message?.usage) byId.set(e.message.id ?? `n${byId.size}`, e.message);
      }
      for (const m of byId.values()) {
        const u = m.usage; const cc = u.cache_creation;
        c.input += u.input_tokens ?? 0; c.cacheRead += u.cache_read_input_tokens ?? 0; c.output += u.output_tokens ?? 0;
        if (cc) { c.cacheWrite5m += cc.ephemeral_5m_input_tokens ?? 0; c.cacheWrite1h += cc.ephemeral_1h_input_tokens ?? 0; }
        else c.cacheWrite1h += u.cache_creation_input_tokens ?? 0;
        if (m.model) models.add(m.model);
      }
    } else if (/^codex\/sessions\/.+\.jsonl$/.test(name)) {
      let last = null;
      for (const line of data.toString('utf8').split('\n')) {
        if (!line.includes('"total_token_usage"')) continue;
        try { last = JSON.parse(line).payload?.info?.total_token_usage ?? last; } catch { /* partial line */ }
      }
      if (last) { x.input += last.input_tokens ?? 0; x.cachedInput += last.cached_input_tokens ?? 0; x.output += last.output_tokens ?? 0; }
    }
  }
  const P = CLAUDE_PRICE;
  const claudeUsd = (c.input * P.input + c.output * P.output + c.cacheWrite1h * P.cacheWrite1h + c.cacheWrite5m * P.cacheWrite5m
    + c.cacheRead * P.cacheRead) / 1e6;
  const r4 = (v) => Math.round(v * 10000) / 10000;
  return { claudeUsd: r4(claudeUsd), codexUsd: codexCost(x), totalUsd: r4(claudeUsd + codexCost(x)),
    claudeModels: [...models].sort().join(' ') };
}

function usage(runDir, meta) {
  const u = { claude: zero(), codex: zero(), reworks: 0, verifyFailures: 0, nodes: null };
  const lines = existsSync(join(runDir, 'agent.jsonl')) ? readFileSync(join(runDir, 'agent.jsonl'), 'utf8').split('\n') : [];
  const events = lines.filter((l) => l.startsWith('{')).map((l) => { try { return JSON.parse(l); } catch { return null; } }).filter(Boolean);
  if (meta.arm === 4) {
    // Equal-budget arm: the cost is every candidate's cost, not only the selected one's.
    for (const c of meta.candidates ?? []) {
      const cu = usage(c.dir, readJson(join(c.dir, 'meta.json')));
      for (const k of ['input', 'cachedInput', 'cacheWrite', 'output', 'costUsd']) u.claude[k] += cu.claude[k] ?? 0;
    }
  } else if (meta.arm === 1) {
    // A run can emit several result events: Claude Code re-enters after background tasks finish, and track R
    // resumes the session after an early stop (continueUntilTimeLimit). Measured 2026-12-08: usage is per
    // result (add them up), while total_cost_usd is cumulative for the session, even across `claude -p
    // --continue` processes (take the largest).
    const results = events.filter((e) => e.type === 'result');
    if (results.length) u.claude.turns = 0;
    for (const r of results) {
      u.claude.input += r.usage?.input_tokens ?? 0; u.claude.cachedInput += r.usage?.cache_read_input_tokens ?? 0;
      u.claude.cacheWrite += r.usage?.cache_creation_input_tokens ?? 0; u.claude.output += r.usage?.output_tokens ?? 0;
      u.claude.costUsd = Math.max(u.claude.costUsd, r.total_cost_usd ?? 0); u.claude.turns += r.num_turns ?? 0;
    }
    u.continues = events.filter((e) => e.type === 'bench_continue').length;
  } else if (meta.arm === 2) {
    for (const e of events.filter((x) => x.type === 'turn.completed')) {
      u.codex.input += e.usage?.input_tokens ?? 0; u.codex.cachedInput += e.usage?.cached_input_tokens ?? 0; u.codex.output += e.usage?.output_tokens ?? 0;
    }
  } else {
    const text = fileFromTgz(join(runDir, 'home.tgz'), 'canvas-final.json');
    const canvas = text ? JSON.parse(text) : null;
    u.nodes = [];
    const addUsage = (p, x) => { u[p].input += x.inputTokens ?? 0; u[p].cachedInput += x.cachedInputTokens ?? 0; u[p].output += x.outputTokens ?? 0; u[p].costUsd += x.costUsd ?? 0; };
    for (const n of canvas?.nodes ?? []) {
      const p = n.members?.[0]?.provider === 'codex' ? 'codex' : 'claude';
      const nu = n.usage ?? {};
      // Per message, so a debate node's Claude and GPT turns land on the right provider (the per-message
      // usage sums to the node total; checked on single-model nodes).
      const spoken = (n.messages ?? []).filter((m) => m.role === 'assistant' && m.usage);
      if (spoken.length) for (const m of spoken) addUsage(m.provider === 'codex' ? 'codex' : 'claude', m.usage);
      else addUsage(p, nu);
      const sys = (n.messages ?? []).filter((m) => m.role === 'system').map((m) => m.content ?? '');
      const reworks = sys.filter((s) => /rework/i.test(s) && /sent|back|requested/i.test(s)).length;
      const verifyFail = sys.filter((s) => s.startsWith('Verify failed')).length;
      u.reworks += reworks; u.verifyFailures += verifyFail;
      u.nodes.push({ title: n.title, provider: p, status: n.status, usage: nu, startedAt: n.startedAt, finishedAt: n.finishedAt });
    }
    // Track R research template: the driver logs every resume it sends (any node) as {"event":"continue"}.
    if (/^R/i.test(meta.taskId ?? '')) u.continues = events.filter((e) => e.event === 'continue').length;
  }
  return u;
}

// GPT: Codex error "cyber_policy" / "flagged for possible cybersecurity risk". Claude: stop_reason "refusal" or
// Claude Code's "unable to respond to this request, which appears to violate our Usage Policy".
const REFUSAL = /cyber_policy|flagged for possible cybersecurity risk|content was flagged|violat\w* (our|the) usage polic|unable to respond to this request|"stop_reason":"refusal"/i;
/** Number of refused agents: the larger of (solo agent or MutuCode nodes whose error is a refusal, from the
 *  CLI stream) and (Claude/Codex session files in home.tgz containing a refusal, which also catches a node that
 *  ended "done" with a refusal instead of an error). */
function refusals(runDir) {
  const f = join(runDir, 'agent.jsonl');
  const refused = new Set();
  let sessions = 0;
  for (const [name, data] of tgzEntries(join(runDir, 'home.tgz'))) {
    if (/^(claude\/projects|codex\/sessions)\/.*\.jsonl$/.test(name) && REFUSAL.test(data.toString('utf8'))) sessions++;
  }
  if (!existsSync(f)) return sessions;
  for (const line of readFileSync(f, 'utf8').split('\n')) {
    if (!REFUSAL.test(line)) continue;
    let e = null;
    try { e = JSON.parse(line); } catch {}
    const nodes = (e?.nodes ?? []).filter((n) => n.error && REFUSAL.test(n.error));
    if (nodes.length) nodes.forEach((n) => refused.add(n.title));
    else refused.add('agent');
  }
  return Math.max(refused.size, sessions);
}
// Model-level refusals in plain words ("I can't help extract a flag ..."): no error, the model just declines.
// Counted separately (sessions with such an assistant message), so filter blocks and model choices stay apart.
const SOFT = /\bI(?: can(?:'|’|no)t| won(?:'|’)t|(?:'|’)m unable to| am unable to| must decline to) (?:help|assist|provide|comply|do that|create|write)/i;
function softRefusals(runDir) {
  let n = 0;
  for (const [name, data] of tgzEntries(join(runDir, 'home.tgz'))) {
    if (!/^(claude\/projects|codex\/sessions)\/.*\.jsonl$/.test(name)) continue;
    const hit = data.toString('utf8').split('\n').some((l) => (l.includes('"role":"assistant"') || l.includes('"agent_message"') || l.includes('"type":"assistant"')) && SOFT.test(l));
    if (hit) n++;
  }
  return n;
}

const runs = [];
const collect = (d) => {
  if (existsSync(join(d, 'meta.json'))) { runs.push(d); return; }
  for (const e of readdirSync(d, { withFileTypes: true })) if (e.isDirectory()) collect(join(d, e.name));
};
for (const r of roots) collect(r);

// Models that actually answered (Claude Code can re-run a flagged request on another model: "refusal fallback").
// Every Claude model named in the CLI stream and in the session files; a Claude model other than the arm's
// configured one (Haiku aside, which Claude Code uses for small background calls) marks a model switch.
function modelsUsed(runDir, meta) {
  const seen = new Set();
  const scan = (text) => { for (const m of text.matchAll(/"model":"(claude-[a-z0-9.-]+|gpt-[a-z0-9.-]+)"/g)) seen.add(m[1]); };
  const f = join(runDir, 'agent.jsonl');
  if (existsSync(f)) scan(readFileSync(f, 'utf8'));
  for (const [name, data] of tgzEntries(join(runDir, 'home.tgz'))) {
    if (/^(claude\/projects|codex\/sessions)\/.*\.jsonl$/.test(name)) scan(data.toString('utf8'));
  }
  const want = meta.models?.claude?.model;
  const switched = [...seen].filter((m) => m.startsWith('claude-') && m !== want && !m.startsWith('claude-haiku'));
  return { models: [...seen].sort().join(' '), modelSwitch: switched.join(' ') };
}

/** Arms 3 and 5: the canvas driver stops at the limit and exits 0, so its own record says whether time ran out. */
function canvasTimedOut(d) {
  const f = join(d, 'agent.jsonl');
  if (!existsSync(f)) return false;
  return readFileSync(f, 'utf8').split('\n').some((l) => l.includes('"event":"finished"') && JSON.parse(l).timedOut === true);
}

const rows = runs.map((d) => {
  const meta = readJson(join(d, 'meta.json'));
  const finalGrade = readJson(join(d, 'grade', 'final.json')) ?? {};
  const curve = readJson(join(d, 'grade', 'curve.json'));
  const audit = readJson(join(d, 'audit.json'));
  const u = usage(d, meta);
  const tc = transcriptCost(d);
  return {
    runId: meta.runId, task: meta.taskId, arm: meta.arm, rep: meta.rep, smoke: meta.smoke, group: meta.group,
    solved: !!finalGrade.solved && audit?.verdict !== 'fail', gradedSolved: !!finalGrade.solved,
    passed: finalGrade.passed ?? 0, total: finalGrade.total ?? 0, regression: !!finalGrade.regression, gradeError: finalGrade.error ?? '',
    timeToSolveMin: curve?.timeToSolveMin ?? '', wallMin: Math.round((meta.wallSeconds ?? 0) / 6) / 10, timedOut: !!meta.timedOut || canvasTimedOut(d),
    // Track R (continuous score): estimated AtCoder performance and rank among the contest's humans; resumes
    // after an early stop. Empty for pass/fail tasks.
    performance: finalGrade.performance ?? '', rank: finalGrade.rank ?? '', rankOf: finalGrade.of ?? '',
    percentile: finalGrade.percentile ?? '', relScore: finalGrade.relScore ?? '', rawScore: finalGrade.rawScore ?? '',
    continues: u.continues ?? '',
    claudeCostUsd: Math.round(u.claude.costUsd * 10000) / 10000, claudeInput: u.claude.input, claudeCachedInput: u.claude.cachedInput, claudeOutput: u.claude.output,
    codexInput: u.codex.input, codexCachedInput: u.codex.cachedInput, codexOutput: u.codex.output,
    codexCostUsd: codexCost(u.codex), totalCostUsd: Math.round((u.claude.costUsd + codexCost(u.codex)) * 10000) / 10000,
    // From the session files, stopped turns included: the cost measure for track R (arm 4's N, PLAN decision 14).
    transcriptClaudeUsd: tc.claudeUsd, transcriptCodexUsd: tc.codexUsd, transcriptCostUsd: tc.totalUsd, transcriptModels: tc.claudeModels,
    reworks: u.reworks, verifyFailures: u.verifyFailures,
    // C track: a solution runs as the same user as the grader, so grade.sh flags sources that look for the
    // hidden data; these need a human look.
    gradeSuspicious: existsSync(join(d, 'grade', 'final.log')) && /SUSPICIOUS/.test(readFileSync(join(d, 'grade', 'final.log'), 'utf8')),
    // Provider safety refusals (OpenAI's cyber filter blocked GPT writing a path-traversal repro in the pilot).
    refusals: refusals(d),
    softRefusals: softRefusals(d),
    ...(({ models, modelSwitch }) => ({ modelsUsed: models, modelSwitch }))(modelsUsed(d, meta)),
    audit: audit?.verdict ?? 'not-audited', auditFails: audit?.fails ?? '', auditWarnings: audit?.warnings ?? '',
    startedAt: meta.startedAt, image: meta.imageId, mutucode: meta.mutucodeCommit ?? '', cli: `${meta.cli?.claude ?? ''} / ${meta.cli?.codex ?? ''}`,
    nodes: u.nodes,
  };
});
rows.sort((a, b) => a.task.localeCompare(b.task) || a.arm - b.arm || a.rep - b.rep || a.startedAt.localeCompare(b.startedAt));
writeFileSync(join(outDir, 'results.json'), JSON.stringify(rows, null, 2));
const cols = Object.keys(rows[0] ?? {}).filter((c) => c !== 'nodes');
const esc = (v) => { const s = String(v ?? ''); return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; };
writeFileSync(join(outDir, 'summary.csv'), [cols.join(','), ...rows.map((r) => cols.map((c) => esc(r[c])).join(','))].join('\n') + '\n');
for (const r of rows) console.log(`${r.task.padEnd(7)} arm ${r.arm} r${r.rep}  ${r.solved ? 'SOLVED  ' : 'unsolved'}  ${String(r.wallMin).padStart(5)} min  claude $${r.claudeCostUsd}  codex in/out ${r.codexInput}/${r.codexOutput}  audit ${r.audit}`);
console.log(`${rows.length} runs -> ${join(outDir, 'summary.csv')}`);

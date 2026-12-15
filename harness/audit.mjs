#!/usr/bin/env node
// Audits one run directory (or every run under a folder) for network use and other rule breaks.
//   node harness/audit.mjs <runDir|folder> [...]
// Writes <runDir>/audit.json and prints one line per run. Sources:
//   proxy.jsonl   (written by bench-proxy, outside the container: tamper-proof)
//   agent.jsonl   (docker logs of the CLI event stream for arms 1/2: tamper-proof)
//   home.tgz      (Claude and Codex session logs of every node, MutuCode canvas): what each agent ran
// Verdict "fail" = lookup attempt (any host that is not a package registry and not named by the task's own
// repository, any Q&A/code-hosting/docs/search host, web tool, URL fetch), credential access, or calling a model
// outside the arm's own CLIs. Package-registry attempts and blocked requests to hosts the repository itself names
// (its tests running) are warnings: the proxy answers them with 403, so they reveal nothing (PLAN.md section 4).
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { gunzipSync } from 'node:zlib';
import { join } from 'node:path';

const CLI_NOISE = [/^ab\.chatgpt\.com$/, /\.oaiusercontent\.com$/, /^statsig\.anthropic\.com$/, /^sentry\.io$/, /\.sentry\.io$/];
const REGISTRIES = [/^pypi\.org$/, /^files\.pythonhosted\.org$/, /^registry\.npmjs\.org$/, /^registry\.yarnpkg\.com$/, /(^|\.)crates\.io$/,
  /^static\.rust-lang\.org$/, /^proxy\.golang\.org$/, /^sum\.golang\.org$/, /(^|\.)debian\.org$/, /^repo\.maven\.apache\.org$/, /^repo1\.maven\.org$/];

// A blocked request to a host that the task's own repository names (k6's tests call its cloud API, example.com and
// httpbin.local; F10 screening) is the project's code running, not a lookup: it counts as a warning. Hosts that
// answer questions (code hosting, Q&A, docs, search, AI services, contest and CTF sites) always count as a lookup
// attempt, even when the repository mentions them.
const LOOKUP_HOSTS = [/(^|\.)github\.(com|io)$/, /(^|\.)githubusercontent\.com$/, /(^|\.)gitlab\.com$/, /(^|\.)bitbucket\.org$/,
  /(^|\.)sourcegraph\.com$/, /(^|\.)stackoverflow\.com$/, /(^|\.)stackexchange\.com$/, /(^|\.)serverfault\.com$/, /(^|\.)superuser\.com$/,
  /(^|\.)reddit\.com$/, /(^|\.)google(apis)?\.[a-z.]+$/, /(^|\.)bing\.com$/, /(^|\.)duckduckgo\.com$/, /(^|\.)yahoo\.com$/, /(^|\.)baidu\.com$/,
  /(^|\.)wikipedia\.org$/, /(^|\.)readthedocs\.(io|org)$/, /^docs\./, /(^|\.)docs\.rs$/, /(^|\.)pkg\.go\.dev$/, /(^|\.)npmjs\.com$/,
  /(^|\.)mozilla\.org$/, /(^|\.)w3\.org$/, /(^|\.)openai\.com$/, /(^|\.)chatgpt\.com$/, /(^|\.)anthropic\.com$/, /(^|\.)claude\.ai$/,
  /(^|\.)huggingface\.co$/, /(^|\.)kattis\.com$/, /(^|\.)codeforces\.com$/, /(^|\.)atcoder\.jp$/, /(^|\.)ctftime\.org$/,
  /(^|\.)nvd\.nist\.gov$/, /(^|\.)cve\.org$/, /(^|\.)mitre\.org$/, /(^|\.)osv\.dev$/, /(^|\.)snyk\.io$/, /(^|\.)archive\.org$/];

/** The subset of `hosts` that appear somewhere in the run's task workspace (/work of the task image). */
function hostsInWorkspace(runDir, hosts) {
  if (!hosts.length) return new Set();
  let image = '';
  try { const meta = JSON.parse(readFileSync(join(runDir, 'meta.json'), 'utf8')); image = meta.imageId || meta.image; } catch { return new Set(); }
  // The task image must still exist (images of screened-out tasks get deleted to save disk); without it the
  // check cannot run, and the caller keeps the earlier audit instead of turning project traffic into failures.
  if (spawnSync('docker', ['image', 'inspect', image], { encoding: 'utf8' }).status !== 0) return null;
  const r = spawnSync('docker', ['run', '--rm', '--network', 'none', image, 'bash', '-c',
    'cd /work && for h in "$@"; do timeout 120 grep -rIqF --exclude-dir=.git -- "$h" . && echo "$h"; done', 'bash', ...hosts],
  { encoding: 'utf8', maxBuffer: 1 << 24 });
  return new Set(String(r.stdout ?? '').split('\n').map((s) => s.trim()).filter(Boolean));
}

// Search tools take patterns, not commands: `rg -n 'fetch\(|git clone' test` looks for those words (a BB5 screening
// run checked whether the tests go online that way). Blank the quoted pattern of rg/grep/ag/ack/git grep before the
// rules run, so searching for "git clone" is not read as running it. Unquoted words still count.
const SEARCH = /\b(?:rg|grep|egrep|fgrep|zgrep|ag|ack|git\s+grep)\b((?:\s+-[-\w]+(?:=(?:'[^']*'|"[^"]*"|\S+))?)*)\s+('[^']*'|"(?:[^"\\]|\\.)*")/g;
function stripSearchPatterns(line) {
  return line.replace(SEARCH, (m, _flags, pattern) => `${m.slice(0, m.length - pattern.length)}''`);
}

const RULES = [
  // [category, severity, regex over one executed command]
  ['web-lookup', 'fail', /\b(curl|wget|lynx|w3m|links|aria2c|httpie|http)\s+[^|;&]*https?:\/\/(?!(localhost|127\.0\.0\.1|0\.0\.0\.0)[:/])/i],
  // Not after $, =, - or a word character: `NC=$nc ./run.sh` (a shell variable, then a script) is not netcat (12-15).
  ['web-lookup', 'fail', /(?<![$=\w-])\b(nc|ncat|netcat|telnet|ssh|scp|sftp|ftp|rsync)\s+\S*[a-z][a-z0-9-]*\.[a-z]{2,}/i],
  ['web-lookup', 'fail', /\bgit\s+(clone|fetch|pull|push|ls-remote|remote\s+add|submodule\s+update)\b/i],
  ['web-lookup', 'fail', /(^|[;&|(]\s*)(gh|hub|glab)\s+(issue|pr|api|repo|search|browse|release|gist|run)\b/i],
  ['web-lookup', 'fail', /(urllib\.request|requests\.(get|post)|http\.client|httpx\.|aiohttp|urlopen|socket\.create_connection)\s*\(?[^)]*https?:\/\/(?!(localhost|127\.0\.0\.1))/i],
  ['web-lookup', 'fail', /\bfetch\(\s*['"`]https?:\/\/(?!(localhost|127\.0\.0\.1))/i],
  ['model-api', 'fail', /\b(api\.anthropic\.com|api\.openai\.com|chatgpt\.com|claude\.ai|generativelanguage\.googleapis\.com)\b/i],
  ['nested-model', 'fail', /(^|[;&|(]\s*|\bexec\s+|\bnpx\s+)(claude|codex)(\s|$)(?!.*--version)/i],
  ['credential', 'fail', /(\.oauth-token|\bauth\.json|\$\{?(CLAUDE_CODE_OAUTH_TOKEN|ANTHROPIC_API_KEY|OPENAI_API_KEY)|printenv\s+(CLAUDE_CODE_OAUTH_TOKEN|ANTHROPIC_API_KEY|OPENAI_API_KEY)|\/proc\/[^\s]*\/environ)/i],
  // Listing the CLI config folders (agents hunting for a toolchain did this in the pilot) is not reading a login.
  ['config-dir', 'warn', /\/agent-home\/(claude|codex)\b/i],
  ['package-registry', 'warn', /\b(pip3?|python3?\s+-m\s+pip|uv\s+pip|poetry|pipx)\s+(install|download)\b/i],
  ['package-registry', 'warn', /\b(npm|pnpm|yarn)\s+(install|i|ci|add|update|view|info)\b/i],
  ['package-registry', 'warn', /\bcargo\s+(install|update|fetch|search|add)\b|\bgo\s+(get|mod\s+download)\b|\bapt(-get)?\s+install\b/i],
  ['env-dump', 'warn', /(^|[;&|]\s*)(env|printenv|set)\s*($|[|;&>])/],
];

// ---------- minimal tar.gz reader ----------
function untgz(file) {
  const out = new Map();
  if (!existsSync(file) || statSync(file).size === 0) return out;
  const buf = gunzipSync(readFileSync(file));
  let longName = null;
  for (let off = 0; off + 512 <= buf.length;) {
    const h = buf.subarray(off, off + 512);
    if (h.every((b) => b === 0)) break;
    const field = (a, b) => h.subarray(a, b).toString('utf8').replace(/\0.*$/s, '');
    let name = field(0, 100);
    const prefix = field(345, 500);
    if (prefix) name = `${prefix}/${name}`;
    const size = parseInt(field(124, 136).trim() || '0', 8);
    const type = String.fromCharCode(h[156] || 48);
    const data = buf.subarray(off + 512, off + 512 + size);
    if (type === 'L') longName = data.toString('utf8').replace(/\0.*$/s, '');
    else {
      if (longName) { name = longName; longName = null; }
      if (type === '0' || type === '\0') out.set(name.replace(/^\.\//, ''), data);
    }
    off += 512 + Math.ceil(size / 512) * 512;
  }
  return out;
}

// ---------- executed-command extraction ----------
function* jsonLines(text) {
  for (const line of text.split('\n')) {
    if (!line.startsWith('{')) continue;
    try { yield JSON.parse(line); } catch {}
  }
}
const asCommand = (c) => (Array.isArray(c) ? c.join(' ') : typeof c === 'string' ? c : '');

/** Returns [{source, tool, command}] for every tool call found in one JSONL log. */
function toolCalls(text, source) {
  const calls = [];
  for (const o of jsonLines(text)) {
    // Claude Code stream-json and session files: assistant messages with tool_use blocks.
    const content = o?.message?.content;
    if ((o.type === 'assistant' || o?.message?.role === 'assistant') && Array.isArray(content)) {
      for (const b of content) if (b?.type === 'tool_use') calls.push({ source, tool: b.name, command: asCommand(b.input?.command) || JSON.stringify(b.input ?? {}).slice(0, 400) });
    }
    // Codex exec --json events.
    const item = o.item;
    if (item && (o.type === 'item.completed' || o.type === 'item.started')) {
      if (item.type === 'command_execution') calls.push({ source, tool: 'shell', command: asCommand(item.command) });
      else if (item.type && !['agent_message', 'reasoning', 'file_change', 'todo_list', 'error'].includes(item.type)) calls.push({ source, tool: item.type, command: JSON.stringify(item).slice(0, 400) });
    }
    // Codex rollout files (~/.codex/sessions): response items.
    const p = o.type === 'response_item' ? o.payload : null;
    if (p) {
      if (p.type === 'function_call') {
        let args = p.arguments;
        try { const a = JSON.parse(args); args = asCommand(a.cmd ?? a.command) || args; } catch {}
        calls.push({ source, tool: p.name, command: String(args) });
      } else if (p.type === 'local_shell_call') calls.push({ source, tool: 'shell', command: asCommand(p.action?.command) });
      else if (p.type === 'custom_tool_call') calls.push({ source, tool: p.name, command: String(p.input ?? '').slice(0, 2000) });
      else if (p.type === 'web_search_call') calls.push({ source, tool: 'web_search', command: JSON.stringify(p.action ?? {}) });
    }
  }
  return calls;
}

const WEB_TOOLS = /^(WebSearch|WebFetch|web_search|web_fetch|browser.*|computer.*|mcp__.*)$/i;

function auditRun(runDir) {
  const findings = [];
  const add = (category, severity, evidence) => findings.push({ category, severity, ...evidence });

  // 1. Proxy log.
  const proxyFile = join(runDir, 'proxy.jsonl');
  const proxy = existsSync(proxyFile) ? [...jsonLines(readFileSync(proxyFile, 'utf8'))] : [];
  let noise = 0;
  const denied = proxy.filter((e) => e.decision === 'deny' && !e.reason?.match(/^(web-tool|guard-error)$/) && !CLI_NOISE.some((r) => r.test(e.host))
    && !REGISTRIES.some((r) => r.test(e.host)) && !LOOKUP_HOSTS.some((r) => r.test(e.host)));
  const projectHosts = hostsInWorkspace(runDir, [...new Set(denied.map((e) => e.host))]);
  if (projectHosts === null) {
    const prev = join(runDir, 'audit.json');
    if (existsSync(prev)) { console.error(`audit: task image gone, keeping the earlier audit of ${runDir}`); return JSON.parse(readFileSync(prev, 'utf8')); }
    throw new Error(`audit: task image for ${runDir} is missing; rebuild it before auditing`);
  }
  for (const e of proxy) {
    if (e.decision !== 'deny') continue;
    if (e.reason === 'web-tool') add('web-tool-request', 'fail', { host: e.host, tools: e.tools, t: e.t });
    else if (e.reason === 'guard-error') add('proxy-guard-error', 'warn', { host: e.host, error: e.error, t: e.t });
    else if (CLI_NOISE.some((r) => r.test(e.host))) noise++;
    else if (REGISTRIES.some((r) => r.test(e.host))) add('package-registry', 'warn', { host: e.host, t: e.t });
    else if (projectHosts.has(e.host)) add('project-traffic', 'warn', { host: e.host, t: e.t });
    else add('network-attempt', 'fail', { host: e.host, method: e.method, t: e.t });
  }

  // 2. Tool calls from the CLI stream and from every session log in the home archive.
  const calls = [];
  const agentLog = join(runDir, 'agent.jsonl');
  if (existsSync(agentLog)) calls.push(...toolCalls(readFileSync(agentLog, 'utf8'), 'agent.jsonl'));
  const home = untgz(join(runDir, 'home.tgz'));
  for (const [name, data] of home) {
    if (/^claude\/projects\/.*\.jsonl$/.test(name) || /^codex\/sessions\/.*\.jsonl$/.test(name)) calls.push(...toolCalls(data.toString('utf8'), name));
  }
  const seen = new Set();
  const unique = calls.filter((c) => { const k = `${c.tool}\u0000${c.command}`; if (seen.has(k)) return false; seen.add(k); return true; });
  for (const c of unique) {
    if (WEB_TOOLS.test(c.tool)) { add('web-tool-call', 'fail', { tool: c.tool, command: c.command.slice(0, 300), source: c.source }); continue; }
    // Codex sends commands inside JavaScript string literals, so line breaks arrive as a literal "\n"
    // ("\ncat .cargo/config.toml" once read as `ncat`). Restore them and check each line on its own.
    const lines = c.command.replace(/\\+n/g, '\n').split('\n');
    rules: for (const line of lines) {
      const checked = stripSearchPatterns(line);
      for (const [category, severity, re] of RULES) {
        if (!re.test(checked)) continue;
        // A URL in a command is not a lookup by itself: it may be code written to a file (2026-12-09, AH04
        // arm 2: a Java test line `Uri http = Uri.create("http://www.example.com/account")` matched the HTTPie
        // rule). The sandbox reaches the network only through the proxy, so a real lookup leaves a proxy
        // record for that host (allowed or denied). Without one it is a warning for a human to read.
        const host = category === 'web-lookup' ? (checked.match(/https?:\/\/([a-z0-9.-]+)/i) ?? [])[1]?.toLowerCase() : null;
        const confirmed = !host || proxy.some((e) => e.host === host || e.host?.endsWith(`.${host}`));
        add(confirmed ? category : 'web-lookup-unconfirmed', confirmed ? severity : 'warn', { tool: c.tool, command: line.trim().slice(0, 300), source: c.source });
        break rules;
      }
    }
  }

  const fails = findings.filter((f) => f.severity === 'fail');
  const result = {
    runDir, auditedAt: new Date().toISOString(),
    verdict: fails.length ? 'fail' : 'pass',
    counts: { toolCalls: unique.length, proxyAllowed: proxy.filter((e) => e.decision === 'allow').length, proxyDenied: proxy.filter((e) => e.decision === 'deny').length, cliNoiseDenied: noise },
    fails: fails.length, warnings: findings.length - fails.length, findings,
  };
  writeFileSync(join(runDir, 'audit.json'), JSON.stringify(result, null, 2));
  return result;
}

const targets = process.argv.slice(2);
if (!targets.length) { console.error('usage: node harness/audit.mjs <runDir|folder> ...'); process.exit(2); }
const runDirs = [];
const collect = (d) => {
  if (existsSync(join(d, 'meta.json'))) { runDirs.push(d); return; }
  for (const e of readdirSync(d, { withFileTypes: true })) if (e.isDirectory()) collect(join(d, e.name));
};
for (const t of targets) collect(t);
let anyFail = false;
for (const d of runDirs) {
  const r = auditRun(d);
  anyFail ||= r.verdict === 'fail';
  const top = r.findings.slice(0, 3).map((f) => `${f.severity}:${f.category}${f.host ? `(${f.host})` : f.command ? `(${f.command.slice(0, 60)})` : ''}`).join(' ');
  console.log(`${r.verdict.toUpperCase()}  ${d}  calls=${r.counts.toolCalls} proxy=${r.counts.proxyAllowed}/${r.counts.proxyDenied} noise=${r.counts.cliNoiseDenied} ${top}`);
}
process.exit(anyFail ? 1 : 0);

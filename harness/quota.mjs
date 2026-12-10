#!/usr/bin/env node
// Reads both subscriptions' quota with one tiny request each, from inside the agent image (same logins as the runs).
//   node harness/quota.mjs [claude|codex]      prints the JSON; with a provider, only that one is probed
// Used by batch.mjs before every step, and by task builders to stop before the weekly window runs out.
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const docker = (script) => spawnSync('docker', ['run', '--rm', '--network', 'bench-internal', '-e', 'HTTPS_PROXY=http://bench-proxy:3128',
  '-v', 'bench-agent-home:/agent-home', 'mutu-bench/agent', 'bash', '-c', script], { encoding: 'utf8', maxBuffer: 1 << 26 });

/** A usable reading of one provider. A failed probe may carry an empty error text (2026-12-10: that ended a batch). */
export const quotaKnown = (s) => Boolean(s) && !('error' in s)
  && [s.fiveHour, s.fiveHourResetsAt, s.week, s.weekResetsAt].every(Number.isFinite);

export function probeQuota(providers = ['claude', 'codex']) {
  const q = {};
  if (providers.includes('claude')) {
    const c = docker(`export CLAUDE_CODE_OAUTH_TOKEN=$(cat /agent-home/claude/.oauth-token); cd /tmp && echo "reply ok" | timeout 120 claude -p --model claude-haiku-5-5 --output-format stream-json --verbose --tools "" --strict-mcp-config 2>/dev/null | grep rate_limit_event | tail -1`);
    try {
      const w = JSON.parse(c.stdout.trim().split('\n').pop()).rate_limit_info.unifiedWindows;
      q.claude = { fiveHour: w.five_hour.utilization * 100, fiveHourResetsAt: w.five_hour.resetsAt * 1000, week: w.seven_day.utilization * 100, weekResetsAt: w.seven_day.resetsAt * 1000 };
    } catch { q.claude = { error: (c.stdout + c.stderr).slice(-300) || 'empty reply' }; }
  }
  if (providers.includes('codex')) {
    const x = docker(`cd /tmp && echo "reply ok" | timeout 120 codex exec --json --skip-git-repo-check --dangerously-bypass-approvals-and-sandbox -c 'model_reasoning_effort="low"' - >/dev/null 2>&1; f=$(ls -t $(find /agent-home/codex/sessions -name "rollout-*.jsonl") | head -1); grep -o '"rate_limits":{.*' "$f" | tail -1`);
    try {
      const m = x.stdout.trim().split('\n').pop().match(/"primary":\{"used_percent":([\d.]+),"window_minutes":\d+,"resets_at":(\d+)\},"secondary":\{"used_percent":([\d.]+),"window_minutes":\d+,"resets_at":(\d+)\}/);
      q.codex = { fiveHour: Number(m[1]), fiveHourResetsAt: Number(m[2]) * 1000, week: Number(m[3]), weekResetsAt: Number(m[4]) * 1000 };
    } catch { q.codex = { error: (x.stdout + x.stderr).slice(-300) || 'empty reply' }; }
  }
  q.at = new Date().toISOString();
  return q;
}

if (process.argv[1] && fileURLToPath(import.meta.url).toLowerCase() === process.argv[1].toLowerCase()) {
  const which = process.argv[2];
  const q = probeQuota(which ? [which] : undefined);
  console.log(JSON.stringify(q));
  process.exit(Object.values(q).some((v) => v && typeof v === 'object' && v.error) ? 1 : 0);
}

// Runs inside an arm 3 / arm 5 container after start.sh has launched the MutuCode server.
// Creates the canvas from /bench/canvas.json, runs it, prints one JSON line per state change (captured by
// `docker logs`), stops the canvas at the deadline, and saves the final canvas to /agent-home/canvas-final.json.
import { readFileSync, writeFileSync } from 'node:fs';

const API = 'http://127.0.0.1:4174/api';
const spec = JSON.parse(readFileSync('/bench/canvas.json', 'utf8'));
const started = Date.now();
const deadline = started + spec.limitMin * 60_000;
const emit = (event, data = {}) => console.log(JSON.stringify({ t: new Date().toISOString(), elapsedS: Math.round((Date.now() - started) / 1000), event, ...data }));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function call(method, path, body) {
  const res = await fetch(`${API}${path}`, {
    method, headers: { 'Content-Type': 'application/json' }, body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${method} ${path} -> ${res.status} ${text.slice(0, 400)}`);
  return text ? JSON.parse(text) : {};
}

async function waitForServer() {
  for (let i = 0; i < 120; i++) {
    try { await call('GET', '/settings'); return; } catch { await sleep(1000); }
  }
  throw new Error('MutuCode server did not start within 120 s (see /agent-home/mutucode-server.log)');
}

const summary = (canvas) => canvas.nodes.map((n) => ({
  title: n.title, status: n.status, awaitingApproval: !!n.awaitingApproval,
  rework: n.reworkRequest ? n.reworkRequest.targetParentTitle : undefined,
  error: n.errorMessage ? n.errorMessage.slice(0, 300) : undefined,
}));

async function main() {
  await waitForServer();
  await call('PATCH', '/settings', spec.settings);
  const { canvas } = await call('POST', '/canvases', { name: spec.name, workspaceDir: '/work', autoCascade: true });
  const ids = {};
  for (const n of spec.nodes) {
    const members = n.members ?? [n.member];
    const { node } = await call('POST', `/canvases/${canvas.id}/nodes`, {
      title: n.title, prompt: n.prompt, members, kind: members.length > 1 ? 'council' : 'agent',
      useWorktree: false, permissionMode: 'full', position: n.position,
    });
    ids[n.key] = node.id;
    const patch = { ...(n.verifyCommand ? { verifyCommand: n.verifyCommand } : {}), ...(n.council ?? {}) };
    if (Object.keys(patch).length) await call('PATCH', `/canvases/${canvas.id}/nodes/${node.id}`, patch);
  }
  for (const [a, b] of spec.edges) await call('POST', `/canvases/${canvas.id}/edges`, { source: ids[a], target: ids[b] });
  const run = await call('POST', `/canvases/${canvas.id}/run`, {});
  emit('canvas-started', { canvasId: canvas.id, nodes: ids, started: run.startedNodeIds });

  let last = '';
  let quiet = 0;
  let timedOut = false;
  for (;;) {
    await sleep(10_000);
    const { canvas: c } = await call('GET', `/canvases/${canvas.id}`);
    const s = summary(c);
    const key = JSON.stringify(s);
    if (key !== last) { emit('state', { nodes: s }); last = key; }
    if (c.nodes.some((n) => n.awaitingApproval)) { await call('POST', `/canvases/${canvas.id}/approve-all`, {}); emit('approve-all'); }
    // 'waiting' does not count as busy: a node whose parent failed (for example a provider refusal) waits for a
    // human forever. With nobody to step in, 30 s with nothing running or queued ends the run.
    const busy = c.nodes.some((n) => n.status === 'running' || (n.queuedMessages?.length ?? 0) > 0);
    quiet = busy ? 0 : quiet + 1;
    if (quiet >= 3) {
      const stuck = c.nodes.filter((n) => n.status === 'waiting').map((n) => n.title);
      if (stuck.length) emit('stalled', { waiting: stuck, failed: c.nodes.filter((n) => n.status === 'error').map((n) => n.title) });
      break;
    }
    if (Date.now() > deadline) {
      timedOut = true;
      emit('deadline', { limitMin: spec.limitMin });
      await call('POST', `/canvases/${canvas.id}/stop`, {}).catch((e) => emit('stop-error', { error: String(e) }));
      for (let i = 0; i < 24; i++) {
        await sleep(5000);
        const { canvas: s2 } = await call('GET', `/canvases/${canvas.id}`);
        if (!s2.nodes.some((n) => n.status === 'running')) break;
      }
      break;
    }
  }
  const { canvas: final } = await call('GET', `/canvases/${canvas.id}`);
  writeFileSync('/agent-home/canvas-final.json', JSON.stringify(final, null, 2));
  emit('finished', {
    timedOut,
    nodes: final.nodes.map((n) => ({
      title: n.title, status: n.status, usage: n.usage ?? null, messages: n.messages.length,
      startedAt: n.startedAt, finishedAt: n.finishedAt,
    })),
  });
}

main().catch((err) => { emit('driver-error', { error: String(err?.stack ?? err) }); process.exit(1); });

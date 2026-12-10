// Runs inside an arm 3 / arm 5 container after start.sh has launched the MutuCode server.
// Creates the canvas from /bench/canvas.json, runs it, prints one JSON line per state change (captured by
// `docker logs`), stops the canvas at the deadline, and saves the final canvas to /agent-home/canvas-final.json.
// A spec with `phases` (track R research template) is driven on the clock instead: see phased() below.
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const API = 'http://127.0.0.1:4174/api';
const spec = JSON.parse(readFileSync(process.env.DRIVE_SPEC ?? '/bench/canvas.json', 'utf8'));
// Test hooks only (harness/test-drive.sh runs the driver against stub CLIs on a compressed clock); runs use the defaults.
const MINUTE_MS = Number(process.env.DRIVE_MINUTE_MS ?? 60_000);
const POLL_MS = Number(process.env.DRIVE_POLL_MS ?? 10_000);
const started = Date.now();
const deadline = started + spec.limitMin * MINUTE_MS;
const emit = (event, data = {}) => console.log(JSON.stringify({ t: new Date().toISOString(), elapsedS: Math.round((Date.now() - started) / 1000), event, ...data }));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const minute = () => (Date.now() - started) / MINUTE_MS;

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

/** Folders the template's nodes work in, each starting with a copy of the starter solution. */
function setup() {
  for (const dir of spec.setup?.exploreDirs ?? []) {
    mkdirSync(dir, { recursive: true });
    for (const f of ['solution.cpp', 'solution.py']) if (existsSync(join('/work', f))) copyFileSync(join('/work', f), join(dir, f));
  }
}

async function main() {
  await waitForServer();
  setup();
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
    const patch = { ...(n.verifyCommand ? { verifyCommand: n.verifyCommand } : {}), ...(n.council ?? {}),
      ...(n.manualTrigger ? { manualTrigger: true } : {}) };
    if (Object.keys(patch).length) await call('PATCH', `/canvases/${canvas.id}/nodes/${node.id}`, patch);
  }
  for (const [a, b] of spec.edges) await call('POST', `/canvases/${canvas.id}/edges`, { source: ids[a], target: ids[b] });
  const run = await call('POST', `/canvases/${canvas.id}/run`, spec.run ? { nodeIds: spec.run.map((k) => ids[k]) } : {});
  emit('canvas-started', { canvasId: canvas.id, nodes: ids, started: run.startedNodeIds });

  const timedOut = spec.phases ? await phased(canvas.id, ids) : await plain(canvas.id);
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

async function stopAtDeadline(canvasId) {
  emit('deadline', { limitMin: spec.limitMin });
  await call('POST', `/canvases/${canvasId}/stop`, {}).catch((e) => emit('stop-error', { error: String(e) }));
  for (let i = 0; i < 24; i++) {
    await sleep(POLL_MS / 2);
    const { canvas: s2 } = await call('GET', `/canvases/${canvasId}`);
    if (!s2.nodes.some((n) => n.status === 'running')) break;
  }
}

/** Code-track templates: let the cascade run; end when nothing has run for 30 s or at the deadline. */
async function plain(canvasId) {
  let last = '';
  let quiet = 0;
  for (;;) {
    await sleep(POLL_MS);
    const { canvas: c } = await call('GET', `/canvases/${canvasId}`);
    const s = summary(c);
    const key = JSON.stringify(s);
    if (key !== last) { emit('state', { nodes: s }); last = key; }
    if (c.nodes.some((n) => n.awaitingApproval)) { await call('POST', `/canvases/${canvasId}/approve-all`, {}); emit('approve-all'); }
    // 'waiting' does not count as busy: a node whose parent failed (for example a provider refusal) waits for a
    // human forever. With nobody to step in, 30 s with nothing running or queued ends the run.
    const busy = c.nodes.some((n) => n.status === 'running' || (n.queuedMessages?.length ?? 0) > 0);
    quiet = busy ? 0 : quiet + 1;
    if (quiet >= 3) {
      const stuck = c.nodes.filter((n) => n.status === 'waiting').map((n) => n.title);
      if (stuck.length) emit('stalled', { waiting: stuck, failed: c.nodes.filter((n) => n.status === 'error').map((n) => n.title) });
      return false;
    }
    if (Date.now() > deadline) { await stopAtDeadline(canvasId); return true; }
  }
}

/**
 * Track R research template (PLAN decision 14), driven on the clock (spec.phases, minutes from the start):
 * - Plan (debate) runs first; told to conclude at planCapMin, stopped at planStopMin. If it ends without handing off
 *   (stopped, failed), the explorers are started by hand with whatever it produced.
 * - Explore A and B: resumed with a fixed message whenever they stop before wrapUpMin, stopped if still running at
 *   exploreEndMin (no mid-turn message: a node steered in its first turn loses its session, see templates.mjs).
 * - Integrate (manual trigger) starts at exploreEndMin, or earlier once both explorers have finished for good. It is
 *   resumed with the same message as arm 1 until fewer than continueMinLeft minutes remain.
 * - Review (GPT, no edges) runs once at reviewAtMin; its findings are sent to Integrate (queued behind its current
 *   turn; steered in if still queued at reviewSteerMin and Integrate has a session to resume, else left queued).
 * Every resume stops for a node whose resumes end within a minute quickResumes times in a row (as in arm 1).
 */
async function phased(canvasId, ids) {
  const P = spec.phases;
  const M = P.messages;
  const nodePath = (k) => `/canvases/${canvasId}/nodes/${ids[k]}`;
  const resumes = {}; // key -> { n, quick, sentAt, gaveUp }
  const state = { planSteered: false, planStopped: false, integrateStarted: false,
    reviewStarted: false, reviewForwarded: false, reviewQueuedId: null, reviewSteered: false };
  const finished = (n) => n && ['done', 'error', 'stopped'].includes(n.status) && !(n.queuedMessages?.length);
  const busy = (n) => n && (n.status === 'running' || (n.queuedMessages?.length ?? 0) > 0);

  /** Resume a finished node with `message`, applying the quick-resume rule. Returns false once it gave up. */
  async function resume(key, n, message, mode = 'auto') {
    const r = (resumes[key] ??= { n: 0, quick: 0, sentAt: 0, gaveUp: false });
    if (r.gaveUp) return false;
    if (r.sentAt) {
      const ranMs = Date.parse(n.finishedAt ?? '') - r.sentAt;
      r.quick = Number.isFinite(ranMs) && ranMs < MINUTE_MS ? r.quick + 1 : 0;
      if (r.quick >= P.quickResumes) {
        r.gaveUp = true;
        emit('continue-stop', { node: n.title, reason: `${P.quickResumes} resumes in a row ended within a minute` });
        return false;
      }
    }
    r.n += 1; r.sentAt = Date.now();
    emit('continue', { node: n.title, n: r.n, minute: Math.floor(minute()) });
    await call('POST', `${nodePath(key)}/chat`, { message, mode });
    return true;
  }
  const gaveUp = (key) => !!resumes[key]?.gaveUp;

  let last = '';
  for (;;) {
    await sleep(POLL_MS);
    const { canvas: c } = await call('GET', `/canvases/${canvasId}`);
    const s = summary(c);
    const key = JSON.stringify(s);
    if (key !== last) { emit('state', { minute: Math.floor(minute()), nodes: s }); last = key; }
    if (Date.now() > deadline) { await stopAtDeadline(canvasId); return true; }
    const m = minute();
    const get = (k) => c.nodes.find((n) => n.id === ids[k]);
    const plan = get('plan'); const ex = { exploreA: get('exploreA'), exploreB: get('exploreB') };
    const integrate = get('integrate'); const review = get('review');

    // Plan
    if (plan.status === 'running' && m >= P.planCapMin && !state.planSteered) {
      state.planSteered = true;
      emit('steer', { node: 'Plan', minute: Math.floor(m) });
      await call('POST', `${nodePath('plan')}/chat`, { message: M.planConclude, mode: 'steer' }).catch((e) => emit('steer-error', { error: String(e) }));
    } else if (plan.status === 'running' && m >= P.planStopMin && !state.planStopped) {
      state.planStopped = true;
      emit('stop-node', { node: 'Plan', minute: Math.floor(m) });
      await call('POST', `${nodePath('plan')}/stop`, {}).catch((e) => emit('stop-error', { error: String(e) }));
    }
    // A plan that ended without handing off leaves the explorers waiting: start them with what it produced.
    if (!state.integrateStarted && (plan.status === 'error' || plan.status === 'stopped')) {
      for (const k of ['exploreA', 'exploreB']) {
        if (ex[k].status === 'waiting' && !busy(ex[k])) {
          emit('start-node', { node: ex[k].title, reason: `Plan ${plan.status}`, minute: Math.floor(m) });
          await call('POST', `${nodePath(k)}/run`, {}).catch((e) => emit('start-error', { node: ex[k].title, error: String(e) }));
        }
      }
    }

    // Explore phase
    if (!state.integrateStarted) {
      for (const k of ['exploreA', 'exploreB']) {
        const n = ex[k];
        if (m < P.wrapUpMin && finished(n) && n.startedAt) {
          await resume(k, n, M.exploreContinue.replace('{MINUTES}', String(Math.max(1, Math.floor(P.exploreEndMin - m)))));
        }
      }
      const done = (k) => finished(ex[k]) && (m >= P.wrapUpMin || gaveUp(k));
      if (m >= P.exploreEndMin || (done('exploreA') && done('exploreB'))) {
        for (const k of ['exploreA', 'exploreB']) {
          if (ex[k].status === 'running') {
            emit('stop-node', { node: ex[k].title, minute: Math.floor(m) });
            await call('POST', `${nodePath(k)}/stop`, {}).catch((e) => emit('stop-error', { error: String(e) }));
          }
        }
        state.integrateStarted = true;
        emit('start-node', { node: 'Integrate', minute: Math.floor(m) });
        await call('POST', `${nodePath('integrate')}/run`, {}).catch((e) => emit('start-error', { node: 'Integrate', error: String(e) }));
        continue;
      }
    }

    // Review: once, then forward its findings to Integrate.
    if (state.integrateStarted && !state.reviewStarted && m >= P.reviewAtMin) {
      state.reviewStarted = true;
      emit('start-node', { node: 'Review', minute: Math.floor(m) });
      await call('POST', `${nodePath('review')}/run`, {}).catch((e) => emit('start-error', { node: 'Review', error: String(e) }));
    }
    let forwardedNow = false; // this poll's canvas snapshot predates the forward: decide on steering and ending next poll
    if (state.reviewStarted && !state.reviewForwarded && finished(review)) {
      state.reviewForwarded = true;
      forwardedNow = true;
      const text = [...review.messages].reverse().find((x) => x.role === 'assistant' && x.content?.trim())?.content;
      if (review.status !== 'done' || !text) {
        emit('review-missing', { status: review.status });
      } else {
        const res = await call('POST', `${nodePath('integrate')}/chat`, {
          message: `${M.reviewFindings.replace('{MINUTE}', String(Math.floor(m)))}\n\n${text}`, mode: 'auto' });
        state.reviewQueuedId = res.queued ? res.queuedMessage?.id ?? null : null;
        if (resumes.integrate) resumes.integrate.sentAt = 0; // a review turn is not a resume
        emit('review-forwarded', { queued: !!res.queued, minute: Math.floor(m) });
      }
    }
    if (state.reviewQueuedId && !state.reviewSteered && !forwardedNow && m >= P.reviewSteerMin) {
      state.reviewSteered = true;
      if (integrate.queuedMessages?.some((q) => q.id === state.reviewQueuedId)) {
        if (integrate.members?.some((x) => x.sessionId)) {
          emit('steer', { node: 'Integrate', reason: 'review findings still queued', minute: Math.floor(m) });
          await call('POST', `${nodePath('integrate')}/queue/${state.reviewQueuedId}/steer`, {}).catch((e) => emit('steer-error', { error: String(e) }));
        } else {
          emit('review-left-queued', { reason: 'Integrate is still in its first turn (no session to resume)', minute: Math.floor(m) });
        }
      }
    }

    // Integrate: resume like arm 1 until fewer than continueMinLeft minutes remain.
    if (state.integrateStarted && finished(integrate) && integrate.startedAt) {
      const left = Math.floor(spec.limitMin - m);
      if (left >= P.continueMinLeft) await resume('integrate', integrate, P.continueMessage.replace('{MINUTES}', String(left)));
    }
    // Nothing left to do: Integrate gave up, the review has been handled, and nothing runs.
    if (state.integrateStarted && gaveUp('integrate') && state.reviewForwarded && !forwardedNow && !c.nodes.some(busy)) {
      emit('all-finished', { minute: Math.floor(m) });
      return false;
    }
  }
}

main().catch((err) => { emit('driver-error', { error: String(err?.stack ?? err) }); process.exit(1); });

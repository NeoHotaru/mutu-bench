// Screenshots the MutuCode canvas every INTERVAL_S seconds into /frames until the run container goes away
// or the recorder is stopped. Frames are numbered; frames.jsonl maps each frame to its time.
import { appendFileSync, mkdirSync } from 'node:fs';
import { chromium } from 'playwright';

const BASE = 'http://127.0.0.1:4174';
const INTERVAL_S = Number(process.env.INTERVAL_S ?? 10);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
mkdirSync('/frames', { recursive: true });

async function canvasId() {
  for (let i = 0; i < 180; i++) {
    try {
      const res = await fetch(`${BASE}/api/canvases`);
      const { canvases } = await res.json();
      const hit = canvases?.find((c) => c.name === process.env.CANVAS_NAME);
      if (hit) return hit.id;
    } catch {}
    await sleep(1000);
  }
  throw new Error(`no canvas named ${process.env.CANVAS_NAME} after 180 s`);
}

let stopping = false;
process.on('SIGTERM', () => { stopping = true; });

const id = await canvasId();
const browser = await chromium.launch({ args: ['--disable-gpu', '--disable-dev-shm-usage'] });
// 1920x1080 at 1.5x (2880x1620 frames) so node text stays sharp when the footage is cropped or zoomed in editing.
const page = await browser.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1.5 });
await page.addInitScript((cid) => localStorage.setItem('nodemesh.activeCanvas', cid), id);
await page.goto(BASE, { waitUntil: 'networkidle', timeout: 60_000 }).catch(() => {});
await sleep(3000);
const t0 = Date.now();
let n = 0;
let failures = 0;
while (!stopping) {
  const name = `frame-${String(++n).padStart(5, '0')}.jpg`;
  // React Flow's own fit button (padding 0.1, zoom up to 2) makes the nodes fill the canvas area; the page's load-time
  // fit stops at zoom 1.1. Repeated every 5 minutes in case the layout changed; client-side only, harmless if missing.
  if (n % 30 === 1) { await page.click('.react-flow__controls-fitview', { timeout: 3000 }).catch(() => {}); await sleep(600); }
  try {
    await page.screenshot({ path: `/frames/${name}`, type: 'jpeg', quality: 82 });
    appendFileSync('/frames/frames.jsonl', JSON.stringify({ frame: name, t: new Date().toISOString(), elapsedS: Math.round((Date.now() - t0) / 1000) }) + '\n');
    failures = 0;
  } catch (err) {
    n--;
    if (++failures >= 3) break; // the run container (and with it the server) is gone
  }
  for (let i = 0; i < INTERVAL_S * 4 && !stopping; i++) await sleep(250);
}
await browser.close().catch(() => {});

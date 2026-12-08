#!/usr/bin/env node
// Fixed-seed build order for the formal tasks (PLAN.md section 2, "试点后改版").
//   node harness/draw.mjs <pool.json> <seed-hex>
// Each track's candidates are shuffled with a PRNG seeded by <seed-hex> plus the track letter
// (seed = the git commit that froze pool.json, so nobody could pick it after seeing the pool).
// Tasks are built and screened in this order; the first ones that build, pass task-check, survive
// screening and respect the track's constraints fill the track's slots.
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';

const [poolFile, seedHex] = process.argv.slice(2);
if (!poolFile || !/^[0-9a-f]{7,40}$/i.test(seedHex ?? '')) { console.error('usage: node harness/draw.mjs <pool.json> <seed-hex>'); process.exit(2); }
const pool = JSON.parse(readFileSync(poolFile, 'utf8'));

function rng(seedText) {
  // mulberry32 on the first 4 bytes of sha256(seedText)
  let a = createHash('sha256').update(seedText).digest().readUInt32BE(0);
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const out = { seed: seedHex, order: {} };
for (const [track, ids] of Object.entries(pool.tracks)) {
  const r = rng(`${seedHex}:${track}`);
  const a = [...ids];
  for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
  out.order[track] = a;
}
console.log(JSON.stringify(out, null, 2));

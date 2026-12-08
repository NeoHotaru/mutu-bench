#!/usr/bin/env node
// Free-space guard for the drive that holds Docker's data disk (and the run data). On 2026-12-08 builds and
// runs filled drive F: to 0 bytes, which took Docker down for every agent on the host. Everything that builds
// images or starts runs checks this first.
//
//   node harness/diskguard.mjs            exit 0 when there is enough space, 1 (with a message) when not
//   import { diskStatus } from './diskguard.mjs'
//
// BENCH_DOCKER_DRIVE (default F) names the drive, BENCH_MIN_FREE_GB (default 40) the minimum free space.
import { statfsSync } from 'node:fs';

export function diskStatus() {
  const drive = (process.env.BENCH_DOCKER_DRIVE ?? 'F').replace(/[:\\/]+$/, '');
  const minGB = Number(process.env.BENCH_MIN_FREE_GB ?? 40);
  let freeGB = NaN;
  try { const s = statfsSync(`${drive}:/`); freeGB = (s.bavail * s.bsize) / 2 ** 30; } catch { /* unknown drive: report NaN */ }
  const ok = Number.isFinite(freeGB) && freeGB >= minGB;
  return { drive, freeGB, minGB, ok,
    message: `${drive}: has ${Number.isFinite(freeGB) ? freeGB.toFixed(1) : '?'} GB free, the minimum is ${minGB} GB` };
}

if (import.meta.url === `file:///${process.argv[1]?.replace(/\\/g, '/').replace(/^\//, '')}`) {
  const s = diskStatus();
  console.log(s.message);
  process.exit(s.ok ? 0 : 1);
}

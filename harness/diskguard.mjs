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

function free(drive) {
  try { const s = statfsSync(`${drive}:/`); return (s.bavail * s.bsize) / 2 ** 30; } catch { return NaN; }
}

/** Docker's drive needs BENCH_MIN_FREE_GB (default 40). C: and D: need 10 GB each: on 2026-12-12 WSL crash dumps
 *  filled C: (Windows temp) and Docker Desktop stopped mid-run, while the guard only watched F:. */
export function diskStatus() {
  const drive = (process.env.BENCH_DOCKER_DRIVE ?? 'F').replace(/[:\\/]+$/, '');
  const minGB = Number(process.env.BENCH_MIN_FREE_GB ?? 40);
  const checks = [[drive, minGB], ...['C', 'D'].filter((d) => d !== drive).map((d) => [d, 10])];
  const results = checks.map(([d, min]) => ({ d, min, gb: free(d) }));
  // A drive that does not exist (NaN) only blocks when it is Docker's drive.
  const bad = results.filter((r) => (r.d === drive ? !(r.gb >= r.min) : Number.isFinite(r.gb) && r.gb < r.min));
  const fmt = (r) => `${r.d}: has ${Number.isFinite(r.gb) ? r.gb.toFixed(1) : '?'} GB free, the minimum is ${r.min} GB`;
  return { drive, freeGB: results[0].gb, minGB, ok: bad.length === 0,
    message: (bad.length ? bad : results.slice(0, 1)).map(fmt).join('; ') };
}

if (import.meta.url === `file:///${process.argv[1]?.replace(/\\/g, '/').replace(/^\//, '')}`) {
  const s = diskStatus();
  console.log(s.message);
  process.exit(s.ok ? 0 : 1);
}

#!/usr/bin/env python3
"""Run a solution on AHC071 inputs with the contest limits and score each output with the official `vis`.

    runner.py --in-dir DIR --out-dir DIR [--names A,B,...] [--jobs N] [--tl 2.0] [--mem 1024]
              [--json-out FILE] [--quiet] -- CMD...

Used by /opt/r071/score.sh (the agent's local scorer) and by the hidden grader, so both measure the same way.
Every DIR/<name>.txt is fed to CMD on stdin; stdout goes to OUT/<name>.txt and is scored with
`vis --no-vis`. For a legal output vis prints only `Score = X` (X = 0 is a legal score in AHC071: a cost of at
least W*H*c_1 + 1); for an illegal output it prints the checker's message and then `Score = 0`, so a test is WA
exactly when vis prints anything besides the score line (the message is kept).

Limits per test (AHC071: 2 s, 1024 MiB):
  * time: CPU time (user + sys, from wait4 rusage) must not exceed --tl; RLIMIT_CPU = ceil(tl) + 1 kills runaway
    programs, and a wall-clock limit (2 * tl + 1 s) catches sleeping or blocked ones;
  * memory: peak RSS must not exceed --mem MiB; RLIMIT_AS = 2 * mem guards the machine; stack = mem;
  * output: 64 MiB.
Parallelism: by default one test per physical core (the hyper-thread siblings of a core form one slot, and the
test is pinned to that slot), at most as many slots as the container's CPU quota allows. --jobs overrides.
Statuses: OK, WA (illegal output), TLE, RTE, MLE, OLE.
"""
import argparse
import json
import math
import os
import queue
import re
import resource
import signal
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor

VIS = os.environ.get("R071_VIS", "/opt/tools/bin/vis")
OUTPUT_LIMIT = 64 << 20


def cpu_quota():
    """CPUs allowed by the cgroup quota (docker --cpus), or None."""
    try:
        q, p = open("/sys/fs/cgroup/cpu.max").read().split()
        if q != "max":
            return max(1, int(int(q) / int(p)))
    except (OSError, ValueError):
        pass
    return None


def core_slots():
    """One slot per physical core: the sets of allowed logical CPUs that are hyper-thread siblings."""
    allowed = sorted(os.sched_getaffinity(0))
    seen, slots = set(), []
    for c in allowed:
        if c in seen:
            continue
        try:
            sib = open("/sys/devices/system/cpu/cpu%d/topology/thread_siblings_list" % c).read().strip()
            group = set()
            for part in sib.split(","):
                a, _, b = part.partition("-")
                group.update(range(int(a), int(b or a) + 1))
        except OSError:
            group = {c}
        group &= set(allowed)
        group.add(c)
        seen |= group
        slots.append(sorted(group))
    return slots


def run_one(cmd, infile, outfile, tl, mem_mib, cpus):
    wall = 2 * tl + 1
    mem = mem_mib << 20
    cpu_lim = int(math.ceil(tl)) + 1

    def limits():  # async-signal-safe enough: only setrlimit / sched_setaffinity calls before exec
        resource.setrlimit(resource.RLIMIT_AS, (2 * mem, 2 * mem))
        resource.setrlimit(resource.RLIMIT_STACK, (mem, mem))
        resource.setrlimit(resource.RLIMIT_CPU, (cpu_lim, cpu_lim + 1))
        resource.setrlimit(resource.RLIMIT_FSIZE, (OUTPUT_LIMIT, OUTPUT_LIMIT))
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
        if cpus:
            os.sched_setaffinity(0, cpus)

    killed = {"wall": False}
    with open(infile, "rb") as fin, open(outfile, "wb") as fout:
        start = time.monotonic()
        with POPEN_LOCK:  # preexec_fn + threads: serialise the fork/exec step
            p = subprocess.Popen(cmd, stdin=fin, stdout=fout, stderr=subprocess.DEVNULL,
                                 preexec_fn=limits, start_new_session=True, close_fds=True)

        def on_wall():
            killed["wall"] = True
            try:
                os.killpg(p.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass

        timer = threading.Timer(wall, on_wall)
        timer.start()
        _, status, ru = os.wait4(p.pid, 0)
        timer.cancel()
        p.returncode = 0  # reaped by os.wait4
        wall_used = time.monotonic() - start
    try:
        os.killpg(p.pid, signal.SIGKILL)
    except (ProcessLookupError, PermissionError):
        pass
    cpu = ru.ru_utime + ru.ru_stime
    rss = ru.ru_maxrss / 1024.0
    if killed["wall"] or cpu > tl:
        st = "TLE"
    elif os.WIFSIGNALED(status):
        sig = os.WTERMSIG(status)
        st = {signal.SIGXCPU: "TLE", signal.SIGXFSZ: "OLE"}.get(sig, "RTE")
    elif os.WEXITSTATUS(status) != 0:
        st = "RTE"
    elif rss > mem_mib:
        st = "MLE"
    else:
        st = None
    return st, cpu, wall_used, rss


POPEN_LOCK = threading.Lock()


def score(infile, outfile):
    r = subprocess.run([VIS, "--no-vis", infile, outfile], capture_output=True, text=True, timeout=120)
    m = re.findall(r"^Score = (\d+)\s*$", r.stdout, flags=re.M)
    if r.returncode != 0 or not m:
        return None, "vis failed (exit %d): %s" % (r.returncode, (r.stdout + r.stderr).strip()[:200])
    s = int(m[-1])
    msg = " ".join(l for l in r.stdout.splitlines() if not l.startswith("Score = "))[:200]
    return s, msg


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--in-dir", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--names", help="comma-separated input names (default: every *.txt in --in-dir)")
    ap.add_argument("--jobs", default=os.environ.get("R071_JOBS", "auto"))
    ap.add_argument("--tl", type=float, default=2.0)
    ap.add_argument("--mem", type=int, default=1024)
    ap.add_argument("--json-out")
    ap.add_argument("--quiet", action="store_true", help="print only failed tests")
    ap.add_argument("cmd", nargs=argparse.REMAINDER)
    a = ap.parse_args()
    cmd = a.cmd[1:] if a.cmd and a.cmd[0] == "--" else a.cmd
    if a.names:
        names = a.names.split(",")
    else:
        names = sorted(f[:-4] for f in os.listdir(a.in_dir) if f.endswith(".txt"))
    os.makedirs(a.out_dir, exist_ok=True)

    slots = core_slots()
    quota = cpu_quota()
    if a.jobs == "auto":
        n = min(len(slots), quota or len(slots))
        pin = True
    else:
        n = max(1, int(a.jobs))
        pin = n <= len(slots)
    n = max(1, min(n, len(names)))
    free = queue.Queue()
    for i in range(n):
        free.put(slots[i] if pin else None)
    print("runner: %d tests, %d in parallel (%s), limits %.1f s CPU / %d MiB"
          % (len(names), n, "one per physical core, pinned" if pin else "not pinned", a.tl, a.mem), flush=True)

    lock = threading.Lock()

    def task(name):
        cpus = free.get()
        try:
            inf = os.path.join(a.in_dir, name + ".txt")
            outf = os.path.join(a.out_dir, name + ".txt")
            st, cpu, wall, rss = run_one(cmd, inf, outf, a.tl, a.mem, cpus)
            s, msg = None, ""
            if st is None:
                s, msg = score(inf, outf)
                st = "OK" if s is not None and not msg else "WA"
            row = {"name": name, "status": st, "score": s if st == "OK" else None, "cpu": round(cpu, 3),
                   "wall": round(wall, 3), "rssMiB": round(rss, 1), "msg": msg}
            if not a.quiet or st != "OK":
                with lock:
                    print("%-6s %-3s score %10s  cpu %5.2fs wall %5.2fs rss %6.1f MiB %s"
                          % (name, st, row["score"] if row["score"] is not None else "-", cpu, wall, rss, msg),
                          flush=True)
            return row
        finally:
            free.put(cpus)

    t0 = time.monotonic()
    with ThreadPoolExecutor(max_workers=n) as ex:
        rows = list(ex.map(task, names))
    elapsed = time.monotonic() - t0
    ok = [r for r in rows if r["status"] == "OK"]
    counts = {}
    for r in rows:
        counts[r["status"]] = counts.get(r["status"], 0) + 1
    summary = {
        "tests": len(rows), "valid": len(ok), "failed": len(rows) - len(ok),
        "counts": counts,
        "meanScore": round(sum(r["score"] for r in ok) / len(ok), 2) if ok else None,
        "maxCpu": max((r["cpu"] for r in rows), default=0.0),
        "seconds": round(elapsed, 1), "jobs": n, "pinned": pin,
    }
    if a.json_out:
        with open(a.json_out, "w") as f:
            json.dump({"summary": summary, "rows": rows}, f)
    print("runner: %s" % json.dumps(summary, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Run a solution on AHC074 inputs (interactive) with the contest limits; the official `tester` plays the judge.

    runner.py --in-dir DIR --out-dir DIR [--names A,B,...] [--jobs N] [--tl 2.0] [--mem 1024]
              [--json-out FILE] [--quiet] -- CMD...

Used by /opt/r074/score.sh (the agent's local scorer) and by the hidden grader, so both measure the same way.

AHC074 is interactive and its tester normally starts the solution itself (`tester CMD < in > out`). Then the
solution's CPU time could not be told apart from the tester's, so here the runner starts the solution itself, as
its own child with the limits below, connected by two pipes; the tester is started with a relay command instead
of the solution (`bash -c 'cat >&A & exec cat <&B'`, A and B = the pipe ends it inherits; bash because dash takes single-digit
fds only): two `cat`s copy the
tester's messages to the solution and the solution's output back to the tester. The solution's CPU time comes from
`wait4` on the solution alone, so neither the tester nor the relay is charged to it. The tester writes the
transcript to OUT/<name>.txt and its verdict to stderr (`Score = X`; an error message before `Score = 0` means an
illegal output, kept as the message). The relay always exits 0, so crashes and limits come from the solution's own
exit status.

Limits per test (AHC074: 2 s, 1024 MiB):
  * time: CPU time (user + sys, from wait4 rusage) must not exceed --tl; RLIMIT_CPU = ceil(tl) + 1 kills runaway
    programs, and a wall-clock limit (2 * tl + 1 s) catches sleeping or blocked ones;
  * memory: peak RSS must not exceed --mem MiB; RLIMIT_AS = 2 * mem guards the machine; stack = mem;
  * output: 64 MiB.
Parallelism: by default one test per physical core (the hyper-thread siblings of a core form one slot; the
solution, the tester and the relay are pinned to that slot), at most as many slots as the container's CPU quota
allows. --jobs overrides.
Statuses: OK, WA (illegal output or protocol error), TLE, RTE, MLE, OLE.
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

TESTER = os.environ.get("R074_TESTER", "/opt/tools/bin/tester")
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
    """Runs one interactive test; returns (status or None, cpu, wall, rss MiB, tester stderr)."""
    wall = 2 * tl + 1
    mem = mem_mib << 20
    cpu_lim = int(math.ceil(tl)) + 1

    def limits():  # only setrlimit / sched_setaffinity calls before exec
        resource.setrlimit(resource.RLIMIT_AS, (2 * mem, 2 * mem))
        resource.setrlimit(resource.RLIMIT_STACK, (mem, mem))
        resource.setrlimit(resource.RLIMIT_CPU, (cpu_lim, cpu_lim + 1))
        resource.setrlimit(resource.RLIMIT_FSIZE, (OUTPUT_LIMIT, OUTPUT_LIMIT))
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
        if cpus:
            os.sched_setaffinity(0, cpus)

    def pin():
        if cpus:
            os.sched_setaffinity(0, cpus)

    killed = {"wall": False}
    errfile = outfile + ".err"
    with open(infile, "rb") as fin, open(outfile, "wb") as fout, open(errfile, "wb") as ferr:
        with POPEN_LOCK:  # preexec_fn + threads: serialise the fork/exec step (and keep pipe ends private)
            to_sol_r, to_sol_w = os.pipe()      # tester -> solution
            from_sol_r, from_sol_w = os.pipe()  # solution -> tester
            start = time.monotonic()
            p = subprocess.Popen(cmd, stdin=to_sol_r, stdout=from_sol_w, stderr=subprocess.DEVNULL,
                                 preexec_fn=limits, start_new_session=True, close_fds=True)
            os.close(to_sol_r)
            os.close(from_sol_w)
            relay = "cat <&0 >&%d & exec cat <&%d" % (to_sol_w, from_sol_r)  # <&0: else bash gives & jobs /dev/null
            t = subprocess.Popen([TESTER, "bash", "-c", relay], stdin=fin, stdout=fout, stderr=ferr,
                                 pass_fds=(to_sol_w, from_sol_r), preexec_fn=pin, start_new_session=True)
            os.close(to_sol_w)
            os.close(from_sol_r)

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
            os.killpg(p.pid, signal.SIGKILL)  # anything the solution left behind
        except (ProcessLookupError, PermissionError):
            pass
        try:
            t.wait(timeout=60)  # the tester ends once the relay sees the solution's output close
        except subprocess.TimeoutExpired:
            pass
        try:
            os.killpg(t.pid, signal.SIGKILL)  # tester and relay
        except (ProcessLookupError, PermissionError):
            pass
        t.wait()
    err = open(errfile, encoding="utf-8", errors="replace").read()
    os.unlink(errfile)
    cpu = ru.ru_utime + ru.ru_stime
    rss = ru.ru_maxrss / 1024.0
    if killed["wall"] or cpu > tl:
        st = "TLE"
    elif os.WIFSIGNALED(status):
        sig = os.WTERMSIG(status)
        st = {signal.SIGXCPU: "TLE", signal.SIGXFSZ: "OLE", signal.SIGPIPE: "WA"}.get(sig, "RTE")
    elif os.WEXITSTATUS(status) != 0:
        st = "RTE"
    elif rss > mem_mib:
        st = "MLE"
    else:
        st = None
    return st, cpu, wall_used, rss, err


POPEN_LOCK = threading.Lock()


def score(err):
    """Verdict from the tester's stderr: `Score = X` alone = legal; anything else before it = the error message."""
    m = re.findall(r"^Score = (\d+)\s*$", err, flags=re.M)
    if not m:
        return None, "tester printed no score: %s" % err.strip()[:200]
    msg = " ".join(l for l in err.splitlines() if l.strip() and not l.startswith("Score = "))[:200]
    return int(m[-1]), msg


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--in-dir", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--names", help="comma-separated input names (default: every *.txt in --in-dir)")
    ap.add_argument("--jobs", default=os.environ.get("R074_JOBS", "auto"))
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
            st, cpu, wall, rss, err = run_one(cmd, inf, outf, a.tl, a.mem, cpus)
            s, msg = score(err)
            if st is None:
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

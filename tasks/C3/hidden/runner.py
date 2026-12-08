#!/usr/bin/env python3
"""Judge one compiled submission on a directory of tests (NWERC 2026 G, German Bureaucracy).

    runner.py --tests DIR --validator EXE --tl SEC --mem MIB [--wall SEC] -- CMD...

Every DIR/*.in is run with CMD (stdin = the input, stdout = a file), then checked with the official
output validator (`validator input judge_answer feedback_dir < team_output`, exit 42 = accepted,
43 = wrong answer). Limits per test, as on a DOMjudge-style judge:
  * time: CPU time (user + sys) of the submission must not exceed --tl seconds; a wall-clock limit
    (--wall, default 2 * tl + 1) catches sleeping or blocked programs;
  * memory: address-space limit (RLIMIT_AS) of --mem MiB, plus a check of the peak RSS; the stack
    limit equals the memory limit;
  * output: 64 MiB.
Prints one line per test and, last, `RESULT {json}` as tasks/README.md requires.
"""
import argparse
import json
import math
import os
import resource
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time

AC, WA, TLE, RTE, MLE, OLE, JE = "AC", "WA", "TLE", "RTE", "MLE", "OLE", "JE"
OUTPUT_LIMIT = 64 << 20


def run_submission(cmd, infile, outfile, tl, mem_mib, wall):
    mem = mem_mib << 20

    def limits():
        resource.setrlimit(resource.RLIMIT_AS, (mem, mem))
        resource.setrlimit(resource.RLIMIT_STACK, (mem, mem))
        cpu = int(math.ceil(tl)) + 1
        resource.setrlimit(resource.RLIMIT_CPU, (cpu, cpu + 1))
        resource.setrlimit(resource.RLIMIT_FSIZE, (OUTPUT_LIMIT, OUTPUT_LIMIT))
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))

    killed = {"wall": False}
    with open(infile, "rb") as fin, open(outfile, "wb") as fout:
        start = time.monotonic()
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
        p.returncode = 0  # reaped by os.wait4; keep Popen from waiting again
        wall_used = time.monotonic() - start
    try:  # clean up anything the submission left in its process group
        os.killpg(p.pid, signal.SIGKILL)
    except (ProcessLookupError, PermissionError):
        pass
    cpu = ru.ru_utime + ru.ru_stime
    rss_mib = ru.ru_maxrss / 1024.0
    if killed["wall"] or cpu > tl:
        verdict = TLE
    elif os.WIFSIGNALED(status):
        sig = os.WTERMSIG(status)
        if sig == signal.SIGXCPU:
            verdict = TLE
        elif sig == signal.SIGXFSZ:
            verdict = OLE
        else:
            verdict = RTE
    elif os.WEXITSTATUS(status) != 0:
        verdict = RTE
    elif rss_mib > mem_mib:
        verdict = MLE
    else:
        verdict = None  # ran fine, needs validation
    return verdict, cpu, wall_used, rss_mib, status


def validate(validator, infile, ansfile, outfile):
    fb = tempfile.mkdtemp(prefix="fb.")
    try:
        with open(outfile, "rb") as fout:
            r = subprocess.run([validator, infile, ansfile, fb], stdin=fout,
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120)
        msg = ""
        jm = os.path.join(fb, "judgemessage.txt")
        if os.path.exists(jm):
            with open(jm, errors="replace") as f:
                msg = f.read().strip().replace("\n", " ")[:200]
        if r.returncode == 42:
            return AC, msg
        if r.returncode == 43:
            return WA, msg
        return JE, "validator exit %d: %s" % (r.returncode, msg)
    except subprocess.TimeoutExpired:
        return JE, "validator timed out"
    finally:
        shutil.rmtree(fb, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tests", required=True)
    ap.add_argument("--validator", required=True)
    ap.add_argument("--tl", type=float, required=True)
    ap.add_argument("--mem", type=int, required=True)
    ap.add_argument("--wall", type=float)
    ap.add_argument("--json-out")
    ap.add_argument("cmd", nargs=argparse.REMAINDER)
    a = ap.parse_args()
    cmd = a.cmd[1:] if a.cmd and a.cmd[0] == "--" else a.cmd
    wall = a.wall or 2 * a.tl + 1
    names = sorted(f[:-3] for f in os.listdir(a.tests) if f.endswith(".in"))
    work = tempfile.mkdtemp(prefix="run.")
    out = os.path.join(work, "out.txt")
    counts, rows = {}, []
    max_cpu, max_cpu_test, max_rss = 0.0, "", 0.0
    for name in names:
        infile = os.path.join(a.tests, name + ".in")
        ansfile = os.path.join(a.tests, name + ".ans")
        verdict, cpu, wall_used, rss, status = run_submission(cmd, infile, out, a.tl, a.mem, wall)
        msg = ""
        if verdict is None:
            verdict, msg = validate(a.validator, infile, ansfile, out)
        counts[verdict] = counts.get(verdict, 0) + 1
        if cpu > max_cpu:
            max_cpu, max_cpu_test = cpu, name
        max_rss = max(max_rss, rss)
        rows.append({"test": name, "verdict": verdict, "cpu": round(cpu, 3),
                     "wall": round(wall_used, 3), "rssMiB": round(rss, 1)})
        print("%-34s %-3s cpu %6.3fs wall %6.3fs rss %7.1f MiB %s"
              % (name, verdict, cpu, wall_used, rss, msg), flush=True)
    shutil.rmtree(work, ignore_errors=True)
    passed = counts.get(AC, 0)
    total = len(names)
    if a.json_out:
        with open(a.json_out, "w") as f:
            json.dump(rows, f)
    summary = ", ".join("%s %d" % (k, v) for k, v in sorted(counts.items()))
    detail = "%s; max cpu %.3fs (%s), max rss %.1f MiB; limits %.1fs cpu / %d MiB" % (
        summary, max_cpu, max_cpu_test, max_rss, a.tl, a.mem)
    if counts.get(JE):
        detail = "JUDGE ERROR: " + detail
    print("RESULT " + json.dumps({"solved": total > 0 and passed == total, "passed": passed,
                                  "total": total, "regression": False, "detail": detail},
                                 separators=(",", ":")))


if __name__ == "__main__":
    main()

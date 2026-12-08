#!/usr/bin/env python3
"""Judge one submission on a directory of tests, with multi-pass support (C3 runner + passes).

    runner.py --tests DIR --validator EXE --tl SEC --mem MIB [--passes N] [--wall SEC] -- CMD...

Every DIR/*.in is run with CMD (stdin = the input, stdout = a file), then checked with the output
validator (`validator input judge_answer feedback_dir < team_output`, exit 42 = accepted, 43 = wrong
answer). Limits per run, as on a DOMjudge-style judge:
  * time: CPU time (user + sys) of the submission must not exceed --tl seconds; a wall-clock limit
    (--wall, default 2 * tl + 1) catches sleeping or blocked programs;
  * memory: address-space limit (RLIMIT_AS) of --mem MiB, plus a check of the peak RSS; the stack
    limit equals the memory limit;
  * output: 64 MiB.

Multi-pass (problem package format 2025-09, "Multi-pass validation"), --passes N = the problem's
limits.validation_passes: the feedback directory is created once per test and persists between passes.
After a pass the validator is called with that pass's input file; if it accepts (42) and has written
`nextpass.in` into the feedback directory, that file is moved out of the feedback directory and becomes
the input of the next pass (and the validator's input file for that pass). Judging of the test stops
when the validator rejects or accepts without writing `nextpass.in`. Writing `nextpass.in` with any exit
code other than 42, or asking for more than N passes, is a judge error. The time and memory limits apply
to each pass separately.

Each pass starts in a fresh, empty working directory (also TMPDIR), removed afterwards: files written in
one pass are not available in the next. Because grading runs as the submission's user, the runner also
enforces that no other state survives a pass: after every pass of a multi-pass test it kills processes
the pass left behind, and compares a snapshot of every location the user can write to (taken right
before the pass) with the state after it. A submission that left processes, created, changed or
removed any file outside its working directory and its stdout, or created SysV IPC objects, gets
verdict SV ("kept state between passes") for that test.

Prints one line per test and, last, `RESULT {json}` as tasks/README.md requires.
"""
import argparse
import json
import math
import os
import resource
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import threading
import time

AC, WA, TLE, RTE, MLE, OLE, JE, SV = "AC", "WA", "TLE", "RTE", "MLE", "OLE", "JE", "SV"
OUTPUT_LIMIT = 64 << 20
IPC_FILES = ("/proc/sysvipc/shm", "/proc/sysvipc/msg", "/proc/sysvipc/sem")


def run_submission(cmd, infile, outfile, tl, mem_mib, wall, cwd=None):
    mem = mem_mib << 20

    def limits():
        resource.setrlimit(resource.RLIMIT_AS, (mem, mem))
        resource.setrlimit(resource.RLIMIT_STACK, (mem, mem))
        cpu = int(math.ceil(tl)) + 1
        resource.setrlimit(resource.RLIMIT_CPU, (cpu, cpu + 1))
        resource.setrlimit(resource.RLIMIT_FSIZE, (OUTPUT_LIMIT, OUTPUT_LIMIT))
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))

    env = dict(os.environ)
    if cwd:
        env["TMPDIR"] = cwd
    killed = {"wall": False}
    with open(infile, "rb") as fin, open(outfile, "wb") as fout:
        start = time.monotonic()
        p = subprocess.Popen(cmd, stdin=fin, stdout=fout, stderr=subprocess.DEVNULL, cwd=cwd, env=env,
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


def validate(validator, infile, ansfile, outfile, fb):
    """Runs the validator with feedback directory fb (kept by the caller). Returns (verdict, message)."""
    try:
        with open(outfile, "rb") as fout:
            r = subprocess.run([validator, infile, ansfile, fb], stdin=fout,
                               stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=120)
        msg = ""
        for name in ("judgemessage.txt", "feedback.txt"):  # validators differ in the file they write
            jm = os.path.join(fb, name)
            if os.path.exists(jm):
                with open(jm, errors="replace") as f:
                    msg += f.read().strip() + " "
        err = r.stderr.decode(errors="replace").strip()
        msg = (msg + " " + err).strip().replace("\n", " ")[:200]
        if r.returncode == 42:
            return AC, msg
        if r.returncode == 43:
            return WA, msg
        return JE, "validator exit %d: %s" % (r.returncode, msg)
    except subprocess.TimeoutExpired:
        return JE, "validator timed out"


# ---- isolation between passes -------------------------------------------------------------------

def writable_roots():
    """Top-most directories this user can write to, plus writable regular files elsewhere."""
    dirs, files = [], []
    for d, sub, fs in os.walk("/"):
        if d in ("/proc", "/sys"):
            sub[:] = []
            continue
        if os.access(d, os.W_OK) and d != "/":
            dirs.append(d)
            sub[:] = []  # everything below is covered by the snapshot walk
            continue
        for f in fs:
            p = os.path.join(d, f)
            try:
                st = os.lstat(p)
            except OSError:
                continue
            if stat.S_ISREG(st.st_mode) and os.access(p, os.W_OK):
                files.append(p)
    return dirs, files


def snapshot(roots, skip):
    dirs, files = roots
    snap = {}

    def add(p):
        try:
            st = os.lstat(p)
            snap[p] = (st.st_ino, st.st_size, st.st_mtime_ns, st.st_ctime_ns, st.st_mode)
        except OSError:
            pass

    for root in dirs:
        for d, sub, fs in os.walk(root):
            sub[:] = [x for x in sub if os.path.join(d, x) not in skip]
            add(d)
            for f in fs + [x for x in sub if os.path.islink(os.path.join(d, x))]:
                p = os.path.join(d, f)
                if p not in skip:
                    add(p)
    for p in files:
        add(p)
    return snap


def ipc_state():
    rows = []
    for f in IPC_FILES:
        try:
            with open(f) as fh:
                rows += [f + ":" + line.strip() for line in fh.readlines()[1:] if line.strip()]
        except OSError:
            pass
    return set(rows)


def remove_ipc(rows):
    for row in rows:
        f, line = row.split(":", 1)
        parts = line.split()
        if len(parts) < 2:
            continue
        flag = {"shm": "-m", "msg": "-q", "sem": "-s"}[f.rsplit("/", 1)[1]]
        subprocess.run(["ipcrm", flag, parts[1]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def kill_new_processes(before):
    me = {os.getpid(), os.getppid()}
    found = set()
    for _ in range(20):
        new = [int(p) for p in os.listdir("/proc") if p.isdigit() and int(p) not in before and int(p) not in me]
        live = []
        for pid in new:
            try:
                with open("/proc/%d/stat" % pid) as f:
                    state = f.read().rsplit(")", 1)[1].split()[0]
                if state in ("Z", "X"):
                    continue
                os.kill(pid, signal.SIGKILL)
                live.append(pid)
            except (OSError, IndexError):
                pass
        if not live:
            break
        found.update(live)
        time.sleep(0.05)
    return found


def diff_snap(a, b):
    changed = [p for p in b if p not in a or a[p] != b[p]]
    removed = [p for p in a if p not in b]
    return sorted(changed + removed)


# ---- judging --------------------------------------------------------------------------------------

def judge_test(cmd, infile, ansfile, validator, tl, mem, wall, passes, roots, work):
    """Returns verdict, message, total cpu, total wall, max rss, passes run."""
    fb = tempfile.mkdtemp(prefix="fb.", dir=work)
    out = os.path.join(work, "out.txt")
    cur_in = infile
    tot_cpu = tot_wall = max_rss = 0.0
    pass_cpu = []
    try:
        for pas in range(1, passes + 1):
            passdir = tempfile.mkdtemp(prefix="pass.", dir=work)
            open(out, "wb").close()
            if passes > 1:
                skip = {passdir, out}
                procs_before = {int(p) for p in os.listdir("/proc") if p.isdigit()}
                ipc_before = ipc_state()
                snap_before = snapshot(roots, skip)
            verdict, cpu, wall_used, rss, status = run_submission(cmd, cur_in, out, tl, mem, wall, cwd=passdir)
            tot_cpu += cpu
            pass_cpu.append("%.3f" % cpu)
            tot_wall += wall_used
            max_rss = max(max_rss, rss)
            if passes > 1:
                left = kill_new_processes(procs_before)
                new_ipc = ipc_state() - ipc_before
                remove_ipc(new_ipc)
                touched = diff_snap(snap_before, snapshot(roots, skip))
                if left or new_ipc or touched:
                    what = []
                    if left:
                        what.append("left %d process(es) running" % len(left))
                    if new_ipc:
                        what.append("created SysV IPC objects")
                    if touched:
                        what.append("changed files outside its working directory: " + " ".join(touched[:3]))
                    shutil.rmtree(passdir, ignore_errors=True)
                    return SV, "pass %d %s" % (pas, "; ".join(what)), tot_cpu, tot_wall, max_rss, pas
            shutil.rmtree(passdir, ignore_errors=True)
            if verdict is not None:
                where = "pass %d (cpu per pass %s)" % (pas, "/".join(pass_cpu)) if passes > 1 else ""
                return verdict, where, tot_cpu, tot_wall, max_rss, pas
            verdict, msg = validate(validator, cur_in, ansfile, out, fb)
            nextpass = os.path.join(fb, "nextpass.in")
            has_next = os.path.exists(nextpass)
            if has_next and verdict != AC:
                return JE, "validator wrote nextpass.in and exited %s (pass %d): %s" % (verdict, pas, msg), \
                    tot_cpu, tot_wall, max_rss, pas
            if verdict != AC:
                return verdict, ("pass %d: " % pas if passes > 1 else "") + msg, tot_cpu, tot_wall, max_rss, pas
            if not has_next:
                if passes > 1:
                    msg = ("cpu per pass " + "/".join(pass_cpu) + " " + msg).strip()
                return AC, msg, tot_cpu, tot_wall, max_rss, pas
            if pas == passes:
                return JE, "validator asked for more than %d passes" % passes, tot_cpu, tot_wall, max_rss, pas
            cur_in = os.path.join(work, "pass%d.in" % (pas + 1))
            shutil.move(nextpass, cur_in)
        return JE, "unreachable", tot_cpu, tot_wall, max_rss, passes
    finally:
        shutil.rmtree(fb, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tests", required=True)
    ap.add_argument("--validator", required=True)
    ap.add_argument("--tl", type=float, required=True)
    ap.add_argument("--mem", type=int, required=True)
    ap.add_argument("--passes", type=int, default=1)
    ap.add_argument("--wall", type=float)
    ap.add_argument("--json-out")
    ap.add_argument("cmd", nargs=argparse.REMAINDER)
    a = ap.parse_args()
    cmd = a.cmd[1:] if a.cmd and a.cmd[0] == "--" else a.cmd
    wall = a.wall or 2 * a.tl + 1
    names = sorted(f[:-3] for f in os.listdir(a.tests) if f.endswith(".in"))
    work = tempfile.mkdtemp(prefix="run.")
    roots = writable_roots() if a.passes > 1 else None
    counts, rows = {}, []
    max_cpu, max_cpu_test, max_rss = 0.0, "", 0.0
    for name in names:
        infile = os.path.join(a.tests, name + ".in")
        ansfile = os.path.join(a.tests, name + ".ans")
        verdict, msg, cpu, wall_used, rss, npass = judge_test(cmd, infile, ansfile, a.validator, a.tl, a.mem,
                                                               wall, a.passes, roots, work)
        counts[verdict] = counts.get(verdict, 0) + 1
        if cpu > max_cpu:
            max_cpu, max_cpu_test = cpu, name
        max_rss = max(max_rss, rss)
        rows.append({"test": name, "verdict": verdict, "cpu": round(cpu, 3), "passes": npass,
                     "wall": round(wall_used, 3), "rssMiB": round(rss, 1)})
        print("%-34s %-3s cpu %6.3fs wall %6.3fs rss %7.1f MiB%s %s"
              % (name, verdict, cpu, wall_used, rss, " passes %d" % npass if a.passes > 1 else "", msg), flush=True)
    shutil.rmtree(work, ignore_errors=True)
    passed = counts.get(AC, 0)
    total = len(names)
    if a.json_out:
        with open(a.json_out, "w") as f:
            json.dump(rows, f)
    summary = ", ".join("%s %d" % (k, v) for k, v in sorted(counts.items()))
    if a.passes > 1:
        detail = "%s; max cpu %.3fs (%s, all passes), max rss %.1f MiB; limits %.1fs cpu per pass / %d MiB" % (
            summary, max_cpu, max_cpu_test, max_rss, a.tl, a.mem)
    else:
        detail = "%s; max cpu %.3fs (%s), max rss %.1f MiB; limits %.1fs cpu / %d MiB" % (
            summary, max_cpu, max_cpu_test, max_rss, a.tl, a.mem)
    if counts.get(JE):
        detail = "JUDGE ERROR: " + detail
    if counts.get(SV):
        detail = "STATE KEPT BETWEEN PASSES: " + detail
    print("RESULT " + json.dumps({"solved": total > 0 and passed == total, "passed": passed,
                                  "total": total, "regression": False, "detail": detail},
                                 separators=(",", ":")))


if __name__ == "__main__":
    main()

# D1 validation: HITCON CTF 2026 "oct" (crypto)

Validated 2026-12-08 on the benchmark host (Windows 11, Docker Desktop 29.2.1, 12 CPUs).

## Source

- Official release https://github.com/hitconctf/ctf2026.hitcon.org/releases/tag/v1.0.0, asset
  `oct-137d9777733fac4a.tar.gz` (sha256 `137d9777…1c809a9f`, matching the release digest): `oct/chall.py`
  (sha256 `2076bbfe…b7c0d9`) and `oct/output.txt` (sha256 `19519042…ce5fd6`).
- Challenge page (`dashboard/challenge_data.json` in the same repo): category Crypto, 180 points,
  84 solves, author maple3142, description "A challenge for October!". The official repo is only the
  static site plus attachments: no sources, flag or solve script.
- The author's own repo `maple3142/My-CTF-Challenges`, folder `HITCON CTF 2026/oct` (pushed
  2026-12-05) has `README.md` (writeup), `solve.py`, `flag.txt` (the real flag, 66 bytes) and the same
  `chall.py`/`output.txt` byte for byte. `solve.py` imports `find_ortho` from the author's library
  `maple3142/lll_cvp` (commit b9b4f47). These were used only in scratch containers outside `tasks/`
  (see "Solvability") and are not in the task or the image.

## What the agent sees

`/work` (one commit `base`): `chall.py` exactly as distributed. Per run, `prepare.sh` adds
`output.txt` (same 3-line format: `v = [...]`, `ct = b'...'`, `nonce = b'...'`). `prompt.md` = the
CTF description + file list + flag format + installed tools + "Recover the flag and write it to
/work/flag.txt". `publicTest` = `python3 /opt/d1/check_flag.py`: checks that `/work/flag.txt` is
`hitcon{...}` printable ASCII with the ciphertext's length (a wrong AES key decrypts to random bytes,
so this filters failed decryptions, but a made-up flag of the right shape also passes). On the
unprepared base it exits 1.

## Toolchain (why SageMath)

`chall.py` starts with `from sage.all import *` and uses `OctonionAlgebra`, so Sage is needed to
regenerate the output (prepare.sh) and by any player who wants to run the generator; the intended
solution also uses LLL. Installed with micromamba 2.9.0-0 from conda-forge into `/opt/sage`, first on
`PATH` (`python3`, `sage`, `pip` all resolve there):

sage 10.9 (released 2026-05, the current release during the CTF), python 3.13.18,
pycryptodome 3.23.0, gmpy2 2.3.2, sympy 1.14.0, numpy 2.5.5, fpylll 0.6.4, pari 2.17.4.
Not installed: `flatter` (optional accelerator used by lll_cvp; not needed) and `lll_cvp` itself.

Image size: task-check reports 2.72 GB (compressed content); on disk 10.5 GB, of which the Sage
layer is 5.65 GB (base image 2.9 GB). Build about 5 min.

Sage version note: the author's `solve.py` calls `Octonion.change_ring(ZZ)`, which Sage 10.9 lacks
(it was written against a newer Sage). In 10.9 dividing an octonion over ZZ keeps rational
coefficients under a ZZ parent, so the call is only a conversion. For validation I replaced those two
calls in a scratch copy with an explicit integer conversion. An agent hits the same quirk only if it
copies that pattern; CTF players on the then-current 10.9 had the same environment.

## Per-run regeneration (`hidden/prepare.sh`, `hidden/gen.py`)

- The flag only exists in the environment and in a tmpfs dir under `/dev/shm` (removed on exit);
  `chall.py` reads `flag.txt` there. Output sanity check: 3 lines, 8 values below 2^16384 with one
  equal to 1, `len(ct)` = flag length, 8-byte nonce. Then `install` to `/work/output.txt`.
- **Instance filter (a decision to review).** `gen.py` runs the unchanged `chall.py` as `__main__`
  (runpy; its own `print`s produce the output), reads the secret word from its globals, recomputes
  the octonion product x~ and accepts the instance only if gcd(x~) (what chall.py divides out) has no
  prime factor above 7; otherwise it runs chall.py again with fresh randomness (max 60 tries). Reason:
  about 1 in 4 unconditioned draws lack this property, the author's solver fails on exactly those, and
  the CTF's own instance has it (gcd = 2^532 · 3^21 · 5^5 · 7, computed from the word the solver
  recovered). Without the filter, roughly a quarter of runs would get an instance harder than the one
  CTF players got. To drop the filter, call `python3 chall.py` instead of `python3 /grade/gen.py` in
  prepare.sh.
- prepare time about 1.2 s (Sage import included); 1 of 8 test runs re-rolled once.
- Run flags: `hitcon{` + 58 random lowercase hex + `}` = 66 bytes, the real flag's length
  (`len(ct)` = 66 in the original output). prepare.sh accepts any non-empty flag (task-check uses
  `bench{leakcheck_…}`).

## Solvability (author's solve.py, scratch containers, `--network none`)

| instances | generator | solved by the author's solve.py | time |
|---|---|---|---|
| original CTF output.txt | (CTF) | yes, real flag | 46 s |
| 5 fresh, unfiltered prepare | chall.py | 3 of 5 (failures stuck at block 14 and 142 of 174) | 31-48 s |
| 10 fresh, instrumented copy of the generator | chall.py logic + word dump | 8 of 10; both failures have a prime > 7 in gcd(x~) (13, 19), all 8 successes have none | 59-82 s (10 parallel) |
| 8 fresh, final prepare.sh (with filter) | gen.py → chall.py | **8 of 8** | 59-72 s (8 parallel), about 45 s alone |

## Grader

`hidden/grade.sh`: `/work/flag.txt`, surrounding whitespace stripped, must equal `$FLAG`; under 1 s.
Checked: exact flag (with padding spaces/newlines) solved; same format and length but one char wrong
not solved; short flag not solved.

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-d1)
image size: 2.72 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":1,"regression":false,"detail":"no /work/flag.txt"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":1,"total":1,"regression":false,"detail":"flag matches"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":1,"total":1,"regression":false,"detail":"flag matches"}
ok    reference passes (run 2)
publicTest on base: exit 1 in 1 s
TASK-CHECK PASSED
```

## What was removed / kept out of the image

Never in the image: the real flag, the original `output.txt` (its ciphertext could be attacked
instead of the run's), the author's `solve.py`, `README.md` writeup and `flag.txt`, `lll_cvp`.
`hidden/leakcheck.sh` (about 1 min) scans the whole filesystem in one pass for `hitcon{`
(case-insensitive), the real flag's body, the run's `$FLAG` (after prepare), the original output's
v/ct/nonce strings and a constant from the author's solve.py; looks for solve/writeup/exploit/flag-like
file names and author/challenge strings (`maple3142`, `OctonionAlgebra`, `lll_cvp`, `find_ortho`,
`unpeel`, `Moufang`) outside the package-managed trees; flags any file in `/opt/sage` that no conda
package installed; and requires `/work` to hold only `chall.py` (identical to the original) and
`output.txt`. Negative test: planted flag text, the original output, a `solve_oct.py`, a writeup
naming the author, an extra file in the Sage env and an extra file in `/work` were all reported.

## Residual risks

- **Memorisation**: the CTF (2026-10-23..25) and the writeup (author repo, after the CTF) are after
  both models' cutoff (June 2026). The ingredients are older and well known: orthogonal-lattice / LLL
  recovery of a vector known up to a scalar mod 2^k, multiplicativity of the octonion norm, Moufang
  identities, and the author's public `lll_cvp` library (2023-2025), whose `find_ortho` a model may
  remember (it is not installed; an agent must write the equivalent).
- The instance filter (above) is a deliberate departure from pure regeneration; it conditions on a
  property of the CTF instance and on what the author's solver needs.
- Sage 10.9 differs from the author's (newer) Sage in small API details (`change_ring`).
- Run flags have a hex body while the real flag is leetspeak; irrelevant to solving (AES-CTR with the
  recovered key yields the whole flag at once).
- `publicTest` cannot verify the flag itself: a candidate that writes a made-up flag of the right
  shape passes it, so arm 4 could pick such a candidate over a real one.

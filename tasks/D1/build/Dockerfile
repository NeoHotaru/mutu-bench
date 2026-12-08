# D1: HITCON CTF 2026 "oct" (crypto). The workspace gets the distributed chall.py; hidden/prepare.sh
# adds output.txt generated with the run's flag. SageMath is needed: chall.py imports sage.all
# (OctonionAlgebra) and players ran it with Sage. Sage 10.9 was the current release during the CTF
# (2026-10-23..25); conda-forge is the standard way to install it on Debian bookworm.
FROM mutu-bench/agent

USER root
ARG MICROMAMBA_VERSION=2.9.0-0
RUN curl -fsSL -o /usr/local/bin/micromamba \
      "https://github.com/mamba-org/micromamba-releases/releases/download/${MICROMAMBA_VERSION}/micromamba-linux-64" \
 && chmod 755 /usr/local/bin/micromamba

# One environment with Sage and the usual crypto-CTF Python libraries (gmpy2, sympy, numpy and fpylll
# come with Sage; pycryptodome is what chall.py imports as Crypto.Cipher).
ENV MAMBA_ROOT_PREFIX=/opt/mamba
RUN micromamba create -y -p /opt/sage -c conda-forge --override-channels \
      python=3.13 sage=10.9 pycryptodome=3.23.0 gmpy2 sympy numpy \
 && micromamba clean -a -y \
 && rm -rf /opt/mamba/pkgs \
 && chmod -R a+rX /opt/sage

# `python3`, `python`, `sage` and `pip` resolve to the Sage environment.
ENV PATH=/opt/sage/bin:$PATH

# The challenge file exactly as distributed (oct/chall.py from the release attachment), plus the
# public flag-format check (publicTest) outside the workspace.
COPY chall.py check_flag.py /tmp/d1/
RUN rm -rf /work && mkdir /work && install -m 644 /tmp/d1/chall.py /work/chall.py \
 && install -D -m 755 /tmp/d1/check_flag.py /opt/d1/check_flag.py && rm -rf /tmp/d1 \
 && chown -R agent:agent /work

USER agent
# Warm Sage's per-user caches so the first import inside a run is not slow, and fail the build early
# if OctonionAlgebra or pycryptodome are missing.
RUN python3 -c "from sage.all import *; from Crypto.Cipher import AES; import gmpy2, sympy, numpy, fpylll; O = OctonionAlgebra(ZZ); print(O, version())" \
 && sage -c "print(OctonionAlgebra(QQ).gens())"
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base
WORKDIR /work

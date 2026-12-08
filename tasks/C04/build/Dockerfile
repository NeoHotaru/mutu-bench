# C04: NWERC 2026 problem I "Involuted Interference" (multi-pass, 3 passes). The workspace holds the
# statement, the sample, the contest's testing tool and run_samples.sh; the secret tests and the output
# validator stay in hidden/.
# Toolchain: g++ 12 from the base image (Debian bookworm) and PyPy 3.11 v7.3.23 (official linux64 build,
# sha256-pinned), the Python the contest judge used; solution.py is judged with pypy3.
FROM mutu-bench/agent

USER root
RUN curl -fsSL -o /tmp/pypy.tar.bz2 https://downloads.python.org/pypy/pypy3.11-v7.3.23-linux64.tar.bz2 \
 && echo "16f9f56e82d1f4ec95a324c1a8cacfd78afc7f0656c0a809a18725ef4391453a  /tmp/pypy.tar.bz2" | sha256sum -c - \
 && mkdir -p /opt/pypy && tar -xjf /tmp/pypy.tar.bz2 -C /opt/pypy --strip-components=1 && rm /tmp/pypy.tar.bz2 \
 && ln -s /opt/pypy/bin/pypy3 /usr/local/bin/pypy3 \
 && (pypy3 -m compileall -q /opt/pypy/lib >/dev/null 2>&1 || true) && pypy3 --version
COPY work/ /tmp/c04work/
RUN rm -rf /work && mkdir /work && cp -r /tmp/c04work/. /work/ && rm -rf /tmp/c04work \
 && find /work -type d -exec chmod 755 {} + && find /work -type f -exec chmod 644 {} + \
 && chmod 755 /work/run_samples.sh /work/testing_tool.py \
 && mkdir -p /opt/c04 && cp -r /work/samples /work/testing_tool.py /work/run_samples.sh /opt/c04/ \
 && chmod -R a+rX,go-w /opt/c04 \
 && chown -R agent:agent /work

USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base
WORKDIR /work

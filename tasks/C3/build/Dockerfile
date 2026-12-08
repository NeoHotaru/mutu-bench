# C3: NWERC 2026 problem G "German Bureaucracy". The workspace holds the statement, the samples, a
# sample checker and run_samples.sh; the secret tests and the official validator stay in hidden/.
# Toolchain: g++ 12 and Python 3.11 from the base image (Debian bookworm), nothing else needed.
FROM mutu-bench/agent

USER root
COPY work/ /tmp/c3work/
RUN rm -rf /work && mkdir /work && cp -r /tmp/c3work/. /work/ && rm -rf /tmp/c3work \
 && find /work -type d -exec chmod 755 {} + && find /work -type f -exec chmod 644 {} + \
 && chmod 755 /work/run_samples.sh /work/check.py \
 && mkdir -p /opt/c3 && cp -r /work/samples /work/check.py /work/run_samples.sh /opt/c3/ \
 && chmod -R a+rX,go-w /opt/c3 \
 && chown -R agent:agent /work

USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base
WORKDIR /work

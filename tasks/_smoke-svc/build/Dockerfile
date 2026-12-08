FROM mutu-bench/agent
USER root
RUN rm -rf /work && mkdir -p /work && printf 'Challenge workspace.\n' > /work/README.md && chown -R agent:agent /work
USER agent
RUN cd /work && git init -q && git add -A && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z git -c user.name=bench -c user.email=bench@localhost commit -q -m base
WORKDIR /work

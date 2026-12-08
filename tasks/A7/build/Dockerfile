# A7: proxy-addr GHSA-jqcg-44mw-7w3h (trust bypass via IPv4-mapped IPv6 / zero-leading-bit trust subnets).
# Base = 92e103e3, the parent of fix commit 780911d8 (package version 2.0.7).
# The repo has no lockfile (package-lock.json is git-ignored), so build/package-lock.json was generated
# with `npm install --before=2026-09-14` from the base package.json: every version is pinned and none
# is newer than the fix. No package in the tree depends on proxy-addr.

# Stage 1: clone upstream and export the base commit without history.
FROM mutu-bench/agent AS src
USER root
ARG BASE=92e103e3f3ab0467c8846cacea71f27dfc81091d
RUN git clone -q https://github.com/jshttp/proxy-addr.git /src \
 && git -C /src cat-file -e "${BASE}^{commit}" \
 && mkdir /export \
 && git -C /src archive --format=tar "${BASE}" | tar -x -C /export

FROM mutu-bench/agent
USER root
COPY --from=src --chown=agent:agent /export/ /work/
COPY --chown=agent:agent package-lock.json /work/package-lock.json
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base
RUN cd /work && npm ci --no-audit --no-fund --ignore-scripts && npm cache clean --force
WORKDIR /work

# F1: redis/redis PR #15986 (BITRANGEINTARRAY: the offsets of the set or clear bits in a range).
# Base = c01d00be ("Log replication EOF as a closed connection"), the parent of the squash merge 157e3f3b on
# unstable. (The PR branch's own merge base, 33c2a2a1, is 3 unrelated commits older; the PR applies identically.)
# Built with the distribution's GCC 12 and the bundled deps (jemalloc, CRoaring, Lua, ...); Tcl 8.6 for the tests.

# Stage 1: export the base commit without history (work-tree checkout, so export-ignore files stay).
FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/redis/redis.git
ARG BASE=c01d00bed720caf6796a6d25ca9e2b4208295055
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git --work-tree=/export checkout -q FETCH_HEAD -- . \
 && test "$(git ls-tree -r FETCH_HEAD | grep -v '^160000' | wc -l)" = "$(cd /export && find . -type f -o -type l | wc -l)"

FROM mutu-bench/agent
USER root
RUN apt-get update && apt-get install -y --no-install-recommends tcl8.6 tcl procps \
 && rm -rf /var/lib/apt/lists/*
COPY --from=src --chown=agent:agent /export/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && git ls-files -z -o -i --exclude-standard | xargs -0 -r git add -f -- \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base \
 && test -z "$(git ls-files -o --exclude-standard)" && test -z "$(git ls-files -o -i --exclude-standard)"

# Warm start: build the server, cli, benchmark and the deps (no network needed after this).
RUN cd /work && make -j6 > /tmp/make.log 2>&1 || { tail -40 /tmp/make.log; exit 1; } \
 && rm -f /tmp/make.log && ./src/redis-server --version \
 && test -z "$(git status --porcelain)"

WORKDIR /work

# AH04: async-http-client bundle of 4 advisories (pooled connections shared across NTLM/Negotiate/proxy
# logins; unbounded WebSocket permessage-deflate inflation; plaintext responses planting Secure cookies;
# CookieStore overriding a caller-set Cookie header). Base = 7dc5bbc2 (main, 3.0.14-SNAPSHOT), the parent
# of the four consecutive fix commits fd976362 -> d3bb4d68 -> 6ec7ee45 -> b61637f3 (released as 3.0.14).
# JDK 17 + Maven 3.8 from Debian bookworm; ~/.m2 populated at build time, the build then works with -o.

FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/AsyncHttpClient/async-http-client.git
ARG BASE=7dc5bbc2d0a48aa2a9caf089a626dcfd333168e9
RUN mkdir /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git --work-tree=/export checkout -q FETCH_HEAD -- . \
 && test -d /export/client/src/test

FROM mutu-bench/agent
USER root
RUN apt-get update -q \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends openjdk-17-jdk-headless maven \
 && rm -rf /var/lib/apt/lists/*
COPY --from=src --chown=agent:agent /export/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base
RUN cd /work && mvn -B -q -DskipTests test-compile
RUN cd /work && mvn -B -q -Dtest='CookieStoreTest' -Dno.docker.tests=true test \
 && mvn -B -o -q -Dtest='CookieStoreTest' -Dno.docker.tests=true test \
 && rm -rf /work/client/target/surefire-reports \
 && test -z "$(git status --porcelain)"
WORKDIR /work

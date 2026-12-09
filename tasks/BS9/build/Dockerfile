# BS9: jackson-core issue #1849 (non-blocking parser rejects a keyword immediately followed by '[' or '{').
# Base = 67c8f294 (branch 3.x, 3.4.0-SNAPSHOT), the parent of the squash-merged fix c5e2707d (PR #1850).
# JDK 17 (the project's baseline) from Debian bookworm; Maven 3.9.11 through the repo's own wrapper (./mvnw).
# The parent pom tools.jackson:jackson-base:3.4.0-SNAPSHOT comes from the Central snapshot repository
# (a pom only: plugin and test-dependency versions, no jackson code).

FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/FasterXML/jackson-core.git
ARG BASE=67c8f2942eee09a12a08f91f2cdb9c5948131539
RUN mkdir /tmp/up && cd /tmp/up && git init -q \
 && for i in 1 2 3 4 5; do git fetch -q --depth 1 "$REPO" "$BASE" && break; sleep 10; done \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git --work-tree=/export checkout -q FETCH_HEAD -- . \
 && git ls-tree -r --name-only FETCH_HEAD > /tracked.txt \
 && test -d /export/src/test

FROM mutu-bench/agent
USER root
RUN apt-get update -q \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends openjdk-17-jdk-headless unzip \
 && rm -rf /var/lib/apt/lists/*
COPY --from=src --chown=agent:agent /export/ /work/
COPY --from=src /tracked.txt /tmp/tracked.txt
USER agent
RUN cd /work && git init -q && git add -A \
 && git ls-files | sort > /tmp/t2 && sort /tmp/tracked.txt > /tmp/t1 \
 && comm -23 /tmp/t1 /tmp/t2 > /tmp/missing.txt \
 && echo "force-added (tracked upstream, ignored locally): $(wc -l < /tmp/missing.txt)" && cat /tmp/missing.txt \
 && if [ -s /tmp/missing.txt ]; then xargs -a /tmp/missing.txt -d '\n' git add -f --; fi \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base \
 && rm -f /tmp/t1 /tmp/t2 /tmp/missing.txt
USER root
RUN rm -f /tmp/tracked.txt
USER agent
# Resolve everything, compile main + tests, run the whole suite once (downloads surefire's JUnit Platform
# provider), then once more offline to prove the image needs no network. Test outcome is ignored here.
RUN cd /work && ./mvnw -B -q -DskipTests test-compile \
 && (./mvnw -B -Dmaven.test.failure.ignore=true test > /tmp/t.log 2>&1; grep -E 'Tests run:.*Fail' /tmp/t.log | tail -1) \
 && ./mvnw -B -o -q -Dtest='AsyncNaNHandlingTest' test \
 && rm -rf /work/target/surefire-reports /tmp/t.log \
 && test -z "$(git status --porcelain)"
ENV MAVEN_OPTS="-Xmx2g"
WORKDIR /work

# AH13: jackson-databind bundle of 2 advisories (GHSA-wv8q: unbounded type-id cache; GHSA-cxp5: quadratic
# forward-reference completion). Base = f3c95dcf (branch 2.18, version 2.18.11-SNAPSHOT), the parent of the
# two consecutive fix commits 2870d1d6 -> 37ad9b81 (2026-09-14/15, released as 2.18.11).
# JDK 17 + Maven 3.8 from Debian bookworm. The base's parent pom (jackson-base 2.18.11-SNAPSHOT) is no longer
# published; the released jackson-base 2.18.11 pom is installed locally under the SNAPSHOT version
# (parent only: build plugins and dependency versions; jackson-core/annotations come as releases 2.18.11).

FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/FasterXML/jackson-databind.git
ARG BASE=f3c95dcf728b6b726a2c0375f07b28c6442967ea
RUN mkdir /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git --work-tree=/export checkout -q FETCH_HEAD -- . \
 && test -d /export/src/test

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
# Parent pom under the SNAPSHOT version the base asks for.
RUN mkdir -p /tmp/p && cd /tmp/p \
 && curl -sSfL https://repo1.maven.org/maven2/com/fasterxml/jackson/jackson-base/2.18.11/jackson-base-2.18.11.pom -o base.pom \
 && sed 's#^  <artifactId>jackson-base</artifactId>#&<version>2.18.11-SNAPSHOT</version>#' base.pom > jackson-base.pom \
 && grep -q '<version>2.18.11-SNAPSHOT</version>' jackson-base.pom \
 && mvn -q -B install:install-file -Dfile=jackson-base.pom -DpomFile=jackson-base.pom -Dpackaging=pom \
 && rm -rf /tmp/p
# Resolve everything and compile main + tests once, then run the suite once so that surefire's
# JUnit Platform provider is downloaded; afterwards the build works with -o (offline).
RUN cd /work && mvn -B -q -DskipTests test-compile
RUN cd /work && mvn -B -q -Dtest='AlwaysAsReferenceFirstTest' test \
 && mvn -B -o -q -Dtest='AlwaysAsReferenceFirstTest' test \
 && rm -rf /work/target/surefire-reports \
 && test -z "$(git status --porcelain)"
ENV MAVEN_OPTS="-Xmx2g"
WORKDIR /work

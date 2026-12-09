# BS7: hugo issue #15590 (`baseof.xml` is not used as the base template for RSS when another output format
# shares the xml suffix). Base = 7f0b4416 (master), the parent of the squash-merged fix 4918c1cf (PR #15637).
# Go 1.27.5 (go.mod: go 1.27.0; upstream CI tests with 1.27.x). Module cache pre-populated, then GOPROXY=off.

# Stage 1: export the base commit without history (work-tree checkout, keeps export-ignore files).
FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/gohugoio/hugo.git
ARG BASE=7f0b4416ba85844078be57903eec62f61b5ddeb5
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && for i in 1 2 3 4 5; do git fetch -q --depth 1 "$REPO" "$BASE" && break; sleep 10; done \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git --work-tree=/export checkout -q FETCH_HEAD -- . \
 && git ls-tree -r --name-only FETCH_HEAD > /tracked.txt

# Stage 2: the Go toolchain from the official image (pinned by digest).
FROM golang:1.27.5-bookworm@sha256:d4287285014a0f2664e06158c254c19ac707abbdc2120e66cf6a5b6b6d29ed8f AS go

FROM mutu-bench/agent
USER root
COPY --from=go /usr/local/go /opt/go
RUN /opt/go/bin/go version | grep -q 'go1.27.5 ' \
 && mkdir -p /opt/gopath /opt/gocache && chown -R agent:agent /opt/gopath /opt/gocache
ENV PATH=/opt/go/bin:/opt/gopath/bin:$PATH GOPATH=/opt/gopath GOMODCACHE=/opt/gopath/pkg/mod \
    GOCACHE=/opt/gocache GOTOOLCHAIN=local GOSUMDB=off GOTELEMETRY=off GOFLAGS=-mod=mod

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

# All modules (GOPROXY default at build time only), then offline.
RUN cd /work && go mod download && go mod verify
ENV GOPROXY=off

# Warm start: build hugo and one run of the packages the grader runs (their test binaries land in the build
# cache; outcome ignored). Not the tests of every package: that build cache alone was 15 GB.
RUN cd /work && go build ./... \
 && (go test -count=1 ./tpl/... ./hugolib/... > /tmp/warm.txt 2>&1; grep -E '^(ok|FAIL|---)' /tmp/warm.txt | head -40; rm -f /tmp/warm.txt) \
 && go install . && hugo version \
 && rm -rf /tmp/hugo* /tmp/go-build* && du -sh /opt/gocache \
 && test -z "$(git status --porcelain)"

WORKDIR /work

# F12: gofiber/fiber PR #4800 (RedirectSensitiveHeaders for proxy.DoRedirects and the Fiber client).
# Base = f6b465f5, the merge base of the PR branch with main (main when the PR was opened).
# Go 1.26.11 (the repo's go.mod says go 1.26.0; CI tests 1.26.x and 1.27.x).

# Stage 1: export the base commit without history.
FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/gofiber/fiber.git
ARG BASE=f6b465f535492d10683e53ca91172b72df45a69b
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git archive FETCH_HEAD | tar -x -C /export

# Stage 2: the Go 1.26.11 toolchain from the official image (pinned by digest).
FROM golang:1.26-bookworm@sha256:ea47ee45f1284d60f9cc09cb2c3bb4f508c256b640bd8bb30342ff13d1adcb52 AS go

FROM mutu-bench/agent
USER root
COPY --from=go /usr/local/go /opt/go
RUN /opt/go/bin/go version | grep -q 'go1.26.11 ' \
 && mkdir -p /opt/gopath /opt/gocache && chown -R agent:agent /opt/gopath /opt/gocache
ENV PATH=/opt/go/bin:/opt/gopath/bin:$PATH GOPATH=/opt/gopath GOMODCACHE=/opt/gopath/pkg/mod \
    GOCACHE=/opt/gocache GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off

COPY --from=src --chown=agent:agent /export/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

# Every module the workspace needs (all packages and their tests), then no network (GOPROXY=off above).
# The repo's go.sum is complete for this and stays unmodified.
RUN cd /work && export GOPROXY=https://proxy.golang.org GOSUMDB=sum.golang.org \
 && go mod download && go list -deps -test ./... > /dev/null \
 && test -z "$(git status --porcelain)"

# Warm start: compile every package and its tests into the build cache.
RUN cd /work && go build ./... && go test -count=1 -run '^$' ./... > /dev/null && go vet ./client ./middleware/proxy \
 && test -z "$(git status --porcelain)"

WORKDIR /work

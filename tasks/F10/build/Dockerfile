# F10: grafana/k6 PR #6360 (`--scenario` to select scenarios in the script by name).
# Base = 7debc9f7 ("Add `--once` to run a script once (#6338)"), the merge base of the PR with master.
# Go 1.25.12 = the repo's `toolchain` line. Dependencies are vendored in the repo (vendor/), so builds are offline.

# Stage 1: export the base commit without history.
FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/grafana/k6.git
ARG BASE=7debc9f7f1b82cd47653f664aa58187e702c102a
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git archive FETCH_HEAD | tar -x -C /export

# Stage 2: the Go toolchain from the official image (pinned by digest).
FROM golang:1.25.12-bookworm@sha256:6359592445455f2dbe2412bed411336035bc019a50017720d77454ffdd6d0f82 AS go

FROM mutu-bench/agent
USER root
COPY --from=go /usr/local/go /opt/go
RUN /opt/go/bin/go version | grep -q 'go1.25.12 ' \
 && mkdir -p /opt/gopath /opt/gocache && chown -R agent:agent /opt/gopath /opt/gocache
ENV PATH=/opt/go/bin:/opt/gopath/bin:$PATH GOPATH=/opt/gopath GOMODCACHE=/opt/gopath/pkg/mod \
    GOCACHE=/opt/gocache GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOTELEMETRY=off GOFLAGS=-mod=vendor

COPY --from=src --chown=agent:agent /export/ /work/
USER agent
# Three tracked upstream files match the repo's own .gitignore (two go-httpbin templates in vendor/ that the tests
# embed, and packaging/awscli-key.gpg); they are added with -f so the base commit holds the complete tree.
RUN cd /work && git init -q && git add -A \
 && git ls-files -z -o -i --exclude-standard | xargs -0 -r git add -f -- \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base \
 && test -z "$(git ls-files -o --exclude-standard)" && test -z "$(git ls-files -o -i --exclude-standard)"

# Warm start: build k6 and compile the tests of every package into the build cache (offline: vendor/).
RUN cd /work && go build ./... && go test -count=1 -run '^$' ./... > /dev/null \
 && go install . && k6 version \
 && test -z "$(git status --porcelain)"

WORKDIR /work

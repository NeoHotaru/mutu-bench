# U03: kubernetes-sigs/kustomize issue #4845 (open, no fix exists): quotes around string values (for example
# `key: "${placeholder}"`) are dropped from the build output.
# Workspace = kustomize master at 046e4a16 (2026-11-25), the latest commit of the default branch on 2026-12-09,
# exported without history (work-tree checkout). Go 1.27.1 (the repo's go.work toolchain) in /usr/local/go; module
# cache in /home/agent/go (GOPROXY=off, GOTOOLCHAIN=local); the kustomize CLI and the tests of every module the
# grader runs are pre-built so the first `go test` / `go build` is warm. The warm-up adds lines to the tracked
# go.work.sum; it is restored afterwards, so /work is exactly the base commit (asserted with git status).
FROM mutu-bench/agent

ARG REPO=https://github.com/kubernetes-sigs/kustomize.git
ARG BASE_COMMIT=046e4a1610746b2c8223985b1190463f56c9f2f7
ARG GO_VERSION=1.27.1
ARG GO_SHA256=63d339f0da5ab53635a56f2490a7984dfe12dfcff22ad749f63edaf590168445

USER root
RUN curl -sSfL -o /tmp/go.tgz "https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz" \
 && echo "${GO_SHA256}  /tmp/go.tgz" | sha256sum -c - \
 && tar -C /usr/local -xzf /tmp/go.tgz && rm /tmp/go.tgz \
 && mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE_COMMIT" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE_COMMIT" \
 && rm -rf /work && mkdir /work \
 && git --work-tree=/work checkout -q FETCH_HEAD -- . \
 && cd / && rm -rf /tmp/up \
 && chown -R agent:agent /work

USER agent
ENV PATH=/usr/local/go/bin:/home/agent/go/bin:$PATH GOPATH=/home/agent/go GOTOOLCHAIN=local \
    GOFLAGS=-buildvcs=false
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

# Every module dependency of the workspace (tests included), then warm builds: the CLI (installed as
# /home/agent/go/bin/kustomize) and the test binaries of api, kyaml, kustomize, plugin/builtin and cmd/config
# (cmd/config's e2e package is only compiled: its TestMain needs docker and panics without it).
RUN cd /work && for m in api kyaml kustomize cmd/config plugin/builtin; do (cd $m && go mod download -x 2>/dev/null >/dev/null && go list -deps -test ./... >/dev/null) || exit 1; done \
 && cd /work/kustomize && go install . \
 && cd /work/api && go test -count=1 -run '^$' ./... >/dev/null \
 && cd /work/kyaml && go test -count=1 -run '^$' ./... >/dev/null \
 && cd /work/kustomize && go test -count=1 -run '^$' ./... >/dev/null \
 && cd /work/plugin/builtin && go test -count=1 -run '^$' ./... >/dev/null \
 && cd /work/cmd/config && go test -count=1 -run '^$' $(go list ./... | grep -v /e2e$) >/dev/null \
 && go test -c -o /dev/null ./internal/commands/e2e \
 && kustomize version \
 && cd /work && git checkout -q -- go.work.sum \
 && test -z "$(git status --porcelain)"
ENV GOPROXY=off GOSUMDB=off

WORKDIR /work

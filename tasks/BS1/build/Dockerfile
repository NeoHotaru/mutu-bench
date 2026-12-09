# BS1: nushell issue #19051 (`finally` in a nested `try` does not run). Base = 394a9ec8, the parent of fix commit
# 9fc5f8d1 (PR #19052, squash-merged). Rust 1.96.1 from the repo's rust-toolchain.toml.

# Stage 1: fetch the base commit (depth 1) and export it with a work-tree checkout (keeps export-ignore files).
# Nothing from this stage but the exported tree and the list of upstream-tracked paths reaches the final image.
FROM mutu-bench/agent AS src
USER root
ARG BASE=394a9ec849e07f32d40f2f368573f59552c16e8f
RUN git init -q /src && git -C /src remote add origin https://github.com/nushell/nushell.git \
 && for i in 1 2 3 4 5; do git -C /src fetch -q --depth 1 origin "${BASE}" && break; sleep 10; done \
 && git -C /src cat-file -e "${BASE}^{commit}" \
 && mkdir /export \
 && git -C /src --work-tree=/export checkout -q "${BASE}" -- . \
 && git -C /src ls-tree -r --name-only "${BASE}" > /tracked.txt

FROM mutu-bench/agent
USER root
ENV RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    PATH=/opt/cargo/bin:$PATH
ARG RUSTUP_VERSION=1.28.2
ARG RUSTUP_SHA256=20a06e644b0d9bd2fbdbfd52d42540bdde820ea7df86e92e533c073da0cdd43c
ARG RUST_VERSION=1.96.1
RUN curl -sSfL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
 && echo "${RUSTUP_SHA256}  /tmp/rustup-init" | sha256sum -c - \
 && chmod +x /tmp/rustup-init \
 && /tmp/rustup-init -y -q --no-modify-path --profile minimal --default-toolchain "${RUST_VERSION}" --component rustfmt,clippy \
 && rm /tmp/rustup-init \
 && chown -R agent:agent /opt/rustup /opt/cargo

COPY --from=src --chown=agent:agent /export/ /work/
COPY --from=src /tracked.txt /tmp/tracked.txt
USER agent
# Base commit; paths upstream tracks but the repo's .gitignore matches are added with -f.
RUN cd /work && git init -q && git add -A \
 && git ls-files > /tmp/indexed.txt \
 && sort /tmp/tracked.txt > /tmp/t1 && sort /tmp/indexed.txt > /tmp/t2 \
 && comm -23 /tmp/t1 /tmp/t2 > /tmp/missing.txt \
 && echo "force-added (tracked upstream, ignored locally): $(wc -l < /tmp/missing.txt)" && cat /tmp/missing.txt \
 && if [ -s /tmp/missing.txt ]; then xargs -a /tmp/missing.txt -d '\n' git add -f --; fi \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base \
 && rm -f /tmp/t1 /tmp/t2 /tmp/indexed.txt /tmp/missing.txt
USER root
RUN rm -f /tmp/tracked.txt
USER agent

# All crates of the lockfile (every target platform), then no network.
RUN cd /work && for i in 1 2 3; do cargo fetch --locked && break; sleep 15; done
ENV CARGO_NET_OFFLINE=true
# Lean image: no debug info in dev/test builds (a full debug build of the workspace reached 34 GB). The same value
# is set here as an image-wide variable, so the agents' own builds and the grader use the same profile and stay
# incremental against the pre-built target/.
ENV CARGO_PROFILE_DEV_DEBUG=0

# Warm start: the nu binary, then one run of exactly the test command the grader uses (the packages around the
# try/finally code: nu-command's integration tests, nu-cmd-lang, nu-engine, nu-protocol and the root crate's
# tests; unit and integration tests, no doc-tests). Running it (not only --no-run) also builds the helper
# binaries the test harness needs (nu, plugins, testbins), so grading and agents start warm. The test outcome
# is ignored here; the workspace must stay clean.
RUN cd /work && cargo build --locked \
 && (cargo test --locked --no-fail-fast -p nu -p nu-command -p nu-cmd-lang -p nu-engine -p nu-protocol \
       --lib --bins --tests -- --color never > /tmp/warm.txt 2>&1; \
     grep -E "^test result" /tmp/warm.txt; rm -f /tmp/warm.txt) \
 && test -z "$(git status --porcelain)"

WORKDIR /work

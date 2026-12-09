# U04: typst issue #4359 (references to floating figures point to where the figure is written, not
# where it is laid out). Track U: no upstream fix exists. Base = typst main 6415fd74 (2026-12-07, the
# latest commit of the default branch on 2026-12-09). Rust pinned to 1.98.0, the version upstream CI
# uses (MSRV 1.92, no toolchain file).

# Stage 1: fetch the base commit and export its work tree without history.
FROM mutu-bench/agent AS src
USER root
ARG BASE=6415fd743fd4daa85c4edf07106a30aaebc944bf
RUN git init -q /src \
 && git -C /src fetch -q --depth 1 https://github.com/typst/typst.git "${BASE}" \
 && git -C /src -c advice.detachedHead=false checkout -q FETCH_HEAD \
 && test "$(git -C /src rev-parse HEAD)" = "${BASE}" \
 && rm -rf /src/.git

FROM mutu-bench/agent
USER root
ENV RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    PATH=/opt/cargo/bin:$PATH
ARG RUSTUP_VERSION=1.28.2
ARG RUSTUP_SHA256=20a06e644b0d9bd2fbdbfd52d42540bdde820ea7df86e92e533c073da0cdd43c
ARG RUST_VERSION=1.98.0
# libssl-dev + pkg-config: typst-cli's package downloader links OpenSSL.
RUN apt-get update && apt-get install -y --no-install-recommends libssl-dev pkg-config && rm -rf /var/lib/apt/lists/*
RUN curl -sSfL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
 && echo "${RUSTUP_SHA256}  /tmp/rustup-init" | sha256sum -c - \
 && chmod +x /tmp/rustup-init \
 && /tmp/rustup-init -y -q --no-modify-path --profile minimal --default-toolchain "${RUST_VERSION}" --component rustfmt,clippy \
 && rm /tmp/rustup-init \
 && chown -R agent:agent /opt/rustup /opt/cargo

COPY --from=src --chown=agent:agent /src/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

# All crates and git dependencies of the lockfile, then no network.
RUN cd /work && cargo fetch --locked
ENV CARGO_NET_OFFLINE=true
# Debug builds keep only line tables (file:line in backtraces): with full debug info every test binary
# of the workspace is about 1 GB and the image was 38 GB. Set for the agent and the grader alike, so the
# pre-built artifacts stay valid.
ENV CARGO_PROFILE_DEV_DEBUG=line-tables-only

# Warm start, in one layer: the typst CLI (debug, the workspace's default member) and every test target
# of the workspace, as upstream CI builds them (`cargo test --workspace --no-run`).
RUN cd /work && cargo build --locked \
 && cargo test --locked --workspace --no-run

WORKDIR /work

# BS8: ripgrep issue #3593 (`-v -m N -A k` prints every remaining line as a match on the slow path or
# when the limit falls at the end of a read buffer). Base = 16f9b2e6, the parent of fix commit 991405e8
# (PR #3602, rebase-merged). Rust pinned to 1.99.0 (stable at the time; MSRV 1.96, no toolchain file).

# Stage 1: clone upstream and export the base commit without history. Nothing from this stage but
# the exported tree reaches the final image.
FROM mutu-bench/agent AS src
USER root
ARG BASE=16f9b2e64a42c43a469f72260226a6c65a4c88b9
RUN git clone -q --filter=blob:none https://github.com/BurntSushi/ripgrep.git /src \
 && git -C /src cat-file -e "${BASE}^{commit}" \
 && mkdir /export \
 && git -C /src archive --format=tar "${BASE}" | tar -x -C /export

FROM mutu-bench/agent
USER root
ENV RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    PATH=/opt/cargo/bin:$PATH
ARG RUSTUP_VERSION=1.28.2
ARG RUSTUP_SHA256=20a06e644b0d9bd2fbdbfd52d42540bdde820ea7df86e92e533c073da0cdd43c
ARG RUST_VERSION=1.99.0
RUN curl -sSfL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
 && echo "${RUSTUP_SHA256}  /tmp/rustup-init" | sha256sum -c - \
 && chmod +x /tmp/rustup-init \
 && /tmp/rustup-init -y -q --no-modify-path --profile minimal --default-toolchain "${RUST_VERSION}" --component rustfmt,clippy \
 && rm /tmp/rustup-init \
 && chown -R agent:agent /opt/rustup /opt/cargo

COPY --from=src --chown=agent:agent /export/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

# All crates of the lockfile (every target platform), then no network.
RUN cd /work && cargo fetch --locked
ENV CARGO_NET_OFFLINE=true

# Warm start: every test target of the workspace (default features and with PCRE2, as in CI), and
# the rg binary the integration tests run.
RUN cd /work && cargo build --locked --workspace \
 && cargo test --locked --workspace --no-run \
 && cargo test --locked --workspace --features pcre2 --no-run

WORKDIR /work

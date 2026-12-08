# B16: toml-rs/toml issue #1242 (struct fields renamed to keys with special characters are written as
# unquoted table headers). Base = 6c6a5cdc, the commit fix PR #1245 was based on.
# Rust pinned to 1.99.0 (the repo's CI "RUST_TOOLCHAIN_STABLE"; no rust-toolchain file, MSRV 1.85).

# Stage 1: clone upstream and export the base commit without history. Nothing from this stage but
# the exported tree reaches the final image.
FROM mutu-bench/agent AS src
USER root
ARG BASE=6c6a5cdcdc4d9beb16ff9bdf2dcbf360fc2bc84e
RUN git clone -q https://github.com/toml-rs/toml.git /src \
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

# Warm start: the affected crate's tests and the crates the grader also runs for regressions
# (toml_edit both with default features and with its serde tests).
RUN cd /work && cargo test --locked -p toml --no-run \
 && cargo test --locked -p toml_writer -p toml_edit --no-run \
 && cargo test --locked -p toml_edit --features serde --no-run

WORKDIR /work

# BB6: apache/arrow-rs bundle of two bugs at one base.
#   1. issue #11598 (row format orders Union values differently from lexsort), fixed by PR #11771
#   2. issue #11834 (merge / merge_n panic on dictionaries whose combined values overflow the key type), PR #11925
# Base = 95327018 (main, 2026-10-28), the parent of the #11925 merge; #11771 (merged 2026-11-30) applies
# cleanly on it. Rust 1.99.1 from the repo's rust-toolchain.toml, Cargo.lock tracked in the repo.

# Stage 1: clone upstream and export the base commit without history.
FROM mutu-bench/agent AS src
USER root
ARG BASE=9532701801cf2aada8b1450170c691192ff92bc7
RUN git clone -q --filter=blob:none https://github.com/apache/arrow-rs.git /src \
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
ARG RUST_VERSION=1.99.1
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

# Warm start: the two affected crates' tests (unit tests, doctests are compiled when run) and the
# arrow crate that re-exports them.
RUN cd /work && cargo test --locked -p arrow-row -p arrow-select --no-run \
 && cargo build --locked -p arrow

WORKDIR /work

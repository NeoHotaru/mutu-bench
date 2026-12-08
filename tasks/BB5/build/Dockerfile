# BB5: rollup bundle of two bugs at one base.
#   1. issue #6642 (delete on a namespace import member rendered as `delete id`), fixed by PR #6645
#   2. issue #6650 (system format: destructuring / for-of / for-in assignments to exported bindings), PR #6651
# Base = 6be8a51a (master, 2026-11-08), the parent of the #6645 merge; #6651 applies cleanly on it.
# Rust nightly-2025-07-25 (rust-toolchain.toml) + wasm32 target so that every npm build script
# (build, build:quick, build:napi, build:wasm, build:cjs, update:js) works offline; the native parser
# and wasm parser are pre-built, dist/ is pre-built.

# Stage 1: clone upstream and export the base commit without history.
FROM mutu-bench/agent AS src
USER root
ARG BASE=6be8a51a08d34efdd15d3222de3de050c35ac95f
RUN git clone -q --filter=blob:none https://github.com/rollup/rollup.git /src \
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
ARG RUST_VERSION=nightly-2025-07-25
# cmake: the native parser's mimalloc crate builds its C sources with it.
RUN apt-get update && apt-get install -y --no-install-recommends cmake && rm -rf /var/lib/apt/lists/*
RUN curl -sSfL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
 && echo "${RUSTUP_SHA256}  /tmp/rustup-init" | sha256sum -c - \
 && chmod +x /tmp/rustup-init \
 && /tmp/rustup-init -y -q --no-modify-path --profile minimal --default-toolchain "${RUST_VERSION}" \
      --component rust-src,rustfmt,clippy --target wasm32-unknown-unknown \
 && rm /tmp/rustup-init \
 && chown -R agent:agent /opt/rustup /opt/cargo

COPY --from=src --chown=agent:agent /export/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

# npm dependencies from the repo's lockfile. --ignore-scripts skips the "prepare" script (husky git
# hooks + a release build); its patch-package step is run by hand.
RUN cd /work && npm ci --no-audit --no-fund --ignore-scripts && npx patch-package && npm cache clean --force

# Rust crates of the lockfile, then the full build once: wasm parser (wasm-pack downloads its
# wasm-bindgen and wasm-opt into ~/.cache here, so later builds work offline), AST converters,
# release native parser, all JS bundles. A debug native build runs first so `npm run build:quick` is
# warm; the release build runs last, so the root and dist/ .node files are the release parser.
RUN cd /work/rust && cargo fetch --locked
RUN cd /work && npm run build:napi && npm run build \
 && rm -rf /home/agent/.npm/_cacache
ENV CARGO_NET_OFFLINE=true

WORKDIR /work

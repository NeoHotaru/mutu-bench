# F2: BurntSushi/ripgrep PR #3462 (`--in` / `--in0`: read the paths to search from files or stdin).
# Base = 5302ffae ("feat: add `--max-bytes` flag ..."), the PR's base and the parent of its squash merge f831189d.
# Rust 1.100.0 = stable when the PR was merged (2026-11-22); the workspace's rust-version is 1.96.

# Stage 1: export the base commit without history (work-tree checkout, so export-ignore files stay).
FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/BurntSushi/ripgrep.git
ARG BASE=5302ffaeb2d8b582603f5c88bf352d4c631cf684
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git --work-tree=/export checkout -q FETCH_HEAD -- . \
 && test "$(git ls-tree -r FETCH_HEAD | wc -l)" = "$(cd /export && find . -type f -o -type l | wc -l)"

FROM mutu-bench/agent
USER root
ENV RUSTUP_HOME=/opt/rustup CARGO_HOME=/opt/cargo PATH=/opt/cargo/bin:$PATH
ARG RUSTUP_VERSION=1.28.2
ARG RUSTUP_SHA256=20a06e644b0d9bd2fbdbfd52d42540bdde820ea7df86e92e533c073da0cdd43c
ARG RUST_VERSION=1.100.0
RUN curl -sSfL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
 && echo "${RUSTUP_SHA256}  /tmp/rustup-init" | sha256sum -c - \
 && chmod +x /tmp/rustup-init \
 && /tmp/rustup-init -y -q --no-modify-path --profile minimal --default-toolchain "${RUST_VERSION}" --component rustfmt,clippy \
 && rm /tmp/rustup-init \
 && chown -R agent:agent /opt/rustup /opt/cargo

COPY --from=src --chown=agent:agent /export/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && git ls-files -z -o -i --exclude-standard | xargs -0 -r git add -f -- \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base \
 && test -z "$(git ls-files -o --exclude-standard)" && test -z "$(git ls-files -o -i --exclude-standard)"

# Every crate the workspace needs (Cargo.lock unchanged), then offline only.
RUN cd /work && cargo fetch --locked && test -z "$(git status --porcelain)"
ENV CARGO_NET_OFFLINE=true

# Warm start: build rg and every test target of the workspace (debug; benches need nightly and are left out).
RUN cd /work && cargo build --locked --workspace \
 && cargo test --locked --workspace --no-run 2>&1 | tail -3 \
 && test -z "$(git status --porcelain)"

WORKDIR /work

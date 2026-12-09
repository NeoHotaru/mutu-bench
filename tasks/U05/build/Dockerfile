# U05: gleam issue #6181 (a `<<_:utf8>>` pattern takes the wrong branch on the JavaScript target; the
# Erlang target is correct). Track U: no upstream fix exists. Base = gleam main 9a7b0004 (2026-12-09,
# the latest commit of the default branch on the day of the build). Runtimes as in upstream CI:
# Erlang/OTP 29 (hexpm build for Debian bookworm), Deno 2.2, Bun 1.2, Node.js from the agent image
# (24; CI uses 25). Rust 1.100.1, the stable release on the base date (CI uses "stable").

# Stage 1: fetch the base commit and export its work tree without history.
FROM mutu-bench/agent AS src
USER root
ARG BASE=9a7b0004584900a7cc9762d1d28d192e3a79ada3
RUN git init -q /src \
 && git -C /src fetch -q --depth 1 https://github.com/gleam-lang/gleam.git "${BASE}" \
 && git -C /src -c advice.detachedHead=false checkout -q FETCH_HEAD \
 && test "$(git -C /src rev-parse HEAD)" = "${BASE}" \
 && rm -rf /src/.git

# Erlang/OTP 29.1.3 built for Debian bookworm (the agent image's distribution).
FROM hexpm/erlang:29.1.3-debian-bookworm-20261123-slim@sha256:de249cd4430e8aef919eb0a0d4598d751c19133a6dabd258eeec0d2c8d0dbffe AS erlang

FROM mutu-bench/agent
USER root
ENV RUSTUP_HOME=/opt/rustup \
    CARGO_HOME=/opt/cargo \
    PATH=/opt/cargo/bin:$PATH
ARG RUSTUP_VERSION=1.28.2
ARG RUSTUP_SHA256=20a06e644b0d9bd2fbdbfd52d42540bdde820ea7df86e92e533c073da0cdd43c
ARG RUST_VERSION=1.100.1
ARG DENO_VERSION=2.2.15
ARG DENO_SHA256=70bad6284689e7d20e9dc8fa4feab92b895396ba2bb3faf848e9078b2d75db14
ARG BUN_VERSION=1.2.23
ARG BUN_SHA256=cf0ed0a920799d576ffde4e0cae66d732bf23c2530407f26f59c7831dffe1f0e
RUN apt-get update && apt-get install -y --no-install-recommends unzip libncurses6 libsctp1 \
 && rm -rf /var/lib/apt/lists/*
COPY --from=erlang /usr/local/lib/erlang /usr/local/lib/erlang
RUN for b in ct_run dialyzer epmd erl erlc escript run_erl to_erl typer; do \
      ln -s /usr/local/lib/erlang/bin/$b /usr/local/bin/$b; done \
 && erl -noshell -eval 'io:format("OTP ~s~n", [erlang:system_info(otp_release)]), halt().'
RUN curl -sSfL -o /tmp/deno.zip "https://github.com/denoland/deno/releases/download/v${DENO_VERSION}/deno-x86_64-unknown-linux-gnu.zip" \
 && echo "${DENO_SHA256}  /tmp/deno.zip" | sha256sum -c - \
 && unzip -q /tmp/deno.zip -d /usr/local/bin && rm /tmp/deno.zip \
 && curl -sSfL -o /tmp/bun.zip "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/bun-linux-x64.zip" \
 && echo "${BUN_SHA256}  /tmp/bun.zip" | sha256sum -c - \
 && unzip -q /tmp/bun.zip -d /tmp/bun && mv /tmp/bun/bun-linux-x64/bun /usr/local/bin/bun && rm -rf /tmp/bun /tmp/bun.zip \
 && deno --version && bun --version && node --version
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

# Debug builds keep only line tables (file:line in backtraces): with full debug info the image was
# 16.7 GB. Set for the agent and the grader alike, so the pre-built artifacts stay valid.
ENV CARGO_PROFILE_DEV_DEBUG=line-tables-only

# All crates of the lockfile; then, in one layer: the compiler (debug), the Hex packages of the language
# test project (gleam_stdlib, gleeunit) downloaded with it, every test target of the workspace (as
# upstream CI runs `cargo test --workspace`) and the language test project compiled for both targets
# once. Only `cargo fetch` and `gleam deps download` use the network.
RUN cd /work && cargo fetch --locked
RUN cd /work && cargo build --locked --offline \
 && (cd test/language && /work/target/debug/gleam deps download) \
 && cargo test --locked --offline --workspace --no-run \
 && cd test/language && /work/target/debug/gleam build --target erlang && /work/target/debug/gleam build --target javascript
ENV CARGO_NET_OFFLINE=true

WORKDIR /work

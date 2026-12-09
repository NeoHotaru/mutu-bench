# R073: AtCoder Heuristic Contest 073 "Circles of Inversion" (track R, open-ended optimisation, short contest).
# private/ is git-ignored (AtCoder grants no redistribution licence); restore it with tasks/R073/fetch_private.sh.
# Stage 1 builds the official Rust tools (network only here: cargo fetches the crates pinned in Cargo.lock).
# The agent image gets the binaries, the tools' source (contestants had it; lib.rs holds the scorer), the inputs
# for seeds 0..99, the statement figure, our runner and score.sh. No hidden seeds, no human results.
FROM rust:1.99.1-slim-bookworm AS tools
COPY private/tools/Cargo.toml private/tools/Cargo.lock /src/tools/
COPY private/tools/src /src/tools/src
RUN cd /src/tools && cargo build --release --locked --bins \
 && strip target/release/gen target/release/vis

FROM mutu-bench/agent
USER root
COPY private/tools/ /opt/tools/
COPY --from=tools /src/tools/target/release/gen /src/tools/target/release/vis /opt/tools/bin/
COPY private/statement/fig1_example.svg /opt/r073/statement/
COPY runner.py score.sh /opt/r073/
RUN rm -f /opt/tools/README.html \
 && chmod -R a+rX,go-w /opt/tools /opt/r073 && find /opt/tools /opt/r073 -type f -exec chmod 644 {} + \
 && chmod 755 /opt/tools/bin/* /opt/r073/score.sh /opt/r073/runner.py \
 && rm -rf /work && mkdir -p /work/in && cp /opt/tools/in/*.txt /work/in/ && cp /opt/r073/score.sh /work/ \
 && printf 'out/\n' > /work/.gitignore \
 && chown -R agent:agent /work
ENV PATH=/opt/tools/bin:$PATH
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base
WORKDIR /work

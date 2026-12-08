# F5: simdjson PR #2881 (On-Demand getters for narrower integers and std::float32_t/std::float64_t).
# Base = 6913ee1a, the PR's merge base with master (its parent commit).
# std::float32_t / std::float64_t need C++23 <stdfloat> (GCC >= 13); bookworm ships GCC 12, so GCC 14.3.0
# is taken from the official gcc:14-bookworm image (pinned by digest) and installed to /opt/gcc-14.

# Stage 1: export the base commit without history.
FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/simdjson/simdjson.git
ARG BASE=6913ee1a17a57d23a2e9f458d8e04e96cd43ecab
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git archive FETCH_HEAD | tar -x -C /export

# Stage 2: GCC 14.3.0 (built into /usr/local by the official image), without Go, Fortran and man pages.
FROM gcc:14-bookworm@sha256:5e927c284bf55a7dc796262e311a0703344f62f41f5621eb56843111b1d37e15 AS gcc
RUN mkdir /gcc && cd /usr/local \
 && cp -a bin include lib lib64 libexec /gcc/ \
 && cd /gcc && rm -rf lib64/go lib/python3.11 bin/go bin/gofmt bin/*gfortran* bin/*gccgo* \
    libexec/gcc/x86_64-linux-gnu/*/go1 libexec/gcc/x86_64-linux-gnu/*/f951 libexec/gcc/x86_64-linux-gnu/*/cgo \
    lib64/libgfortran* lib64/libgo* \
 && ls /gcc/bin

FROM mutu-bench/agent
USER root
RUN apt-get update && apt-get install -y --no-install-recommends cmake \
 && rm -rf /var/lib/apt/lists/*
COPY --from=gcc /gcc/ /opt/gcc-14/
RUN echo /opt/gcc-14/lib64 > /etc/ld.so.conf.d/000-gcc-14.conf && ldconfig
ENV PATH=/opt/gcc-14/bin:$PATH CC=/opt/gcc-14/bin/gcc CXX=/opt/gcc-14/bin/g++ \
    CPM_SOURCE_CACHE=/opt/cpm-cache
RUN g++ --version | head -1 && printf '#include <stdfloat>\nint main(){std::float32_t f=1.0f32;return (int)f-1;}\n' > /tmp/t.cpp \
 && g++ -std=c++23 /tmp/t.cpp -o /tmp/t && /tmp/t && rm /tmp/t /tmp/t.cpp \
 && mkdir -p /opt/cpm-cache && chown agent:agent /opt/cpm-cache

COPY --from=src --chown=agent:agent /export/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

# Developer build in C++23 (so the <stdfloat> getters are compiled), without the benchmarks that download
# competing libraries. CPM downloads the remaining dependencies (counters, simdjson-data, cxxopts) into
# /opt/cpm-cache, so a new build directory also configures offline.
RUN cd /work && cmake -S . -B build -DSIMDJSON_DEVELOPER_MODE=ON -DSIMDJSON_CXX_STANDARD=23 \
      -DSIMDJSON_COMPETITION=OFF -DSIMDJSON_GOOGLE_BENCHMARKS=OFF > /tmp/cmake.log \
 && tail -3 /tmp/cmake.log && rm /tmp/cmake.log \
 && cmake --build build -j6 > /tmp/build.log 2>&1 || (tail -40 /tmp/build.log; exit 1); \
    tail -2 /tmp/build.log; rm -f /tmp/build.log

WORKDIR /work

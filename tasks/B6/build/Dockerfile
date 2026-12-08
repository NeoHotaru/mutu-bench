# B6: networkx issue #9003, fix PR #9021. Workspace = upstream commit 6855cd58 (parent of the PR's
# only commit 42f02b09; main when the PR was opened), exported without history.
# networkx needs Python >= 3.12; bookworm has 3.11, so a pinned CPython 3.13 build (python-build-standalone,
# installed with a pinned uv) lives in /opt/python, venv at /opt/venv.
FROM mutu-bench/agent

ARG REPO=https://github.com/networkx/networkx.git
ARG BASE_COMMIT=6855cd586982cc2e4710b8eb87251ccf56674bf1
ARG UV_VERSION=0.13.13
ARG PYTHON_VERSION=3.13.18

USER root
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE_COMMIT" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE_COMMIT" \
 && rm -rf /work && mkdir /work \
 && git archive FETCH_HEAD | tar -x -C /work \
 && cd / && rm -rf /tmp/up \
 && python3 -m venv /tmp/uv && /tmp/uv/bin/pip install --no-cache-dir -q "uv==$UV_VERSION" \
 && UV_PYTHON_INSTALL_DIR=/opt/python /tmp/uv/bin/uv python install --no-bin --no-cache "$PYTHON_VERSION" \
 && rm -rf /tmp/uv /root/.cache \
 && mkdir -p /opt/venv && chown -R agent:agent /work /opt/venv

COPY requirements.txt build-requirements.txt /tmp/req/

USER agent
ENV VIRTUAL_ENV=/opt/venv PATH=/opt/venv/bin:$PATH PIP_DISABLE_PIP_VERSION_CHECK=1
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

RUN /opt/python/cpython-$PYTHON_VERSION-linux-x86_64-gnu/bin/python3 -m venv /opt/venv \
 && pip install --no-cache-dir -q -r /tmp/req/build-requirements.txt -r /tmp/req/requirements.txt \
 && pip install --no-cache-dir -q --no-deps --no-build-isolation -e /work \
 && python -c "import sys, networkx; assert networkx.__file__.startswith('/work/'), networkx.__file__; print(sys.version.split()[0], 'networkx', networkx.__version__)" \
 && rm -rf /home/agent/.cache

WORKDIR /work

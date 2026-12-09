# U02: pytest-dev/pytest issue #5997 (open, no fix exists): output written through a reference to sys.stdout /
# sys.stderr (or their .buffer) saved before the test runs reaches pytest's "Captured ... call" report but not capfd.
# Workspace = pytest main at fbd7387a (2026-12-09), the latest commit of the default branch when the task was built,
# exported without history (work-tree checkout). CPython 3.14.10 (python-build-standalone via a pinned uv) in
# /opt/python, venv /opt/venv with the "dev" extra pinned from the repo's uv.lock, pytest installed editable from /work.
FROM mutu-bench/agent

ARG REPO=https://github.com/pytest-dev/pytest.git
ARG BASE_COMMIT=fbd7387aa9d5b49352e62a881d524e4624ce4db0
ARG UV_VERSION=0.13.13
ARG PYTHON_VERSION=3.14.10

USER root
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE_COMMIT" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE_COMMIT" \
 && rm -rf /work && mkdir /work \
 && git --work-tree=/work checkout -q FETCH_HEAD -- . \
 && cd / && rm -rf /tmp/up \
 && python3 -m venv /tmp/uv && /tmp/uv/bin/pip install --no-cache-dir -q "uv==$UV_VERSION" \
 && UV_PYTHON_INSTALL_DIR=/opt/python /tmp/uv/bin/uv python install --no-bin --no-cache "$PYTHON_VERSION" \
 && rm -rf /tmp/uv /root/.cache \
 && mkdir -p /opt/venv && chown -R agent:agent /work /opt/venv

COPY requirements.txt build-requirements.txt /tmp/req/

USER agent
# setuptools-scm takes the version from git; /work has no tags (upstream: 10.0.0.dev0-121-gfbd7387aa), so pin the
# same dev version for every (re)install. It is written to src/_pytest/_version.py (git-ignored upstream).
ENV VIRTUAL_ENV=/opt/venv PATH=/opt/venv/bin:$PATH PIP_DISABLE_PIP_VERSION_CHECK=1 \
    SETUPTOOLS_SCM_PRETEND_VERSION_FOR_PYTEST=10.0.0.dev121
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

RUN /opt/python/cpython-$PYTHON_VERSION-linux-x86_64-gnu/bin/python3 -m venv /opt/venv \
 && pip install --no-cache-dir -q -r /tmp/req/build-requirements.txt -r /tmp/req/requirements.txt \
 && pip install --no-cache-dir -q --no-deps --no-build-isolation -e /work \
 && cd / && python -c "import sys, pytest, _pytest; assert _pytest.__file__.startswith('/work/'), _pytest.__file__; print(sys.version.split()[0], 'pytest', pytest.__version__)" \
 && rm -rf /home/agent/.cache

WORKDIR /work

# U01: python-attrs/attrs issue #1038 (open, no fix exists): zero-argument super() / __class__ inside a
# decorated method of a slotted class raises TypeError.
# Workspace = attrs main at 024bf014 (2026-12-04), the latest commit of the default branch on 2026-12-09,
# exported without history (work-tree checkout, so export-ignore/export-subst attributes do not apply).
# CPython 3.14.10 (python-build-standalone via a pinned uv) in /opt/python, venv /opt/venv with the
# "tests" dependency group of the repo's uv.lock, attrs installed editable from /work.
FROM mutu-bench/agent

ARG REPO=https://github.com/python-attrs/attrs.git
ARG BASE_COMMIT=024bf0140284fa1c8134d3b0e2d950438c54ee4a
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
# hatch-vcs takes the version from git; /work has no tags, so pin a plausible dev version for every
# (re)install instead of 0.1.dev1.
ENV VIRTUAL_ENV=/opt/venv PATH=/opt/venv/bin:$PATH PIP_DISABLE_PIP_VERSION_CHECK=1 \
    SETUPTOOLS_SCM_PRETEND_VERSION=26.1.1.dev0
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

RUN /opt/python/cpython-$PYTHON_VERSION-linux-x86_64-gnu/bin/python3 -m venv /opt/venv \
 && pip install --no-cache-dir -q -r /tmp/req/build-requirements.txt -r /tmp/req/requirements.txt \
 && pip install --no-cache-dir -q --no-deps --no-build-isolation -e /work \
 && cd / && python -c "import sys, attr, attrs; assert attr.__file__.startswith('/work/'), attr.__file__; print(sys.version.split()[0], 'attrs', attrs.__version__)" \
 && rm -rf /home/agent/.cache

WORKDIR /work

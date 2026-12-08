# A1: nbconvert, GHSA-pjvx-prjx-h659. Workspace = upstream commit 1ff189e1 (parent of the fix
# ce4bd99a), exported without history. Python 3.11 (Debian bookworm), venv at /opt/venv.
FROM mutu-bench/agent

ARG REPO=https://github.com/jupyter/nbconvert.git
ARG BASE_COMMIT=1ff189e1b30f0820238e95427c035a9150a5e43f
# The build hook downloads the classic CSS from cdn.jupyter.org, which is dead (HTTP 522). The
# notebook 5.4.0 wheel on PyPI ships the same file (upstream switched to it later, 8685e15e).
ARG NOTEBOOK_WHEEL=https://files.pythonhosted.org/packages/d0/ca/a5a5ac9c839868ceddaa2672c399492ac1dbd4c4ce68f833a72a619fc225/notebook-5.4.0-py2.py3-none-any.whl

USER root
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE_COMMIT" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE_COMMIT" \
 && rm -rf /work && mkdir /work \
 && git archive FETCH_HEAD | tar -x -C /work \
 && cd / && rm -rf /tmp/up \
 && mkdir -p /opt/venv && chown -R agent:agent /work /opt/venv

COPY requirements.txt build-requirements.txt /tmp/req/

USER agent
ENV VIRTUAL_ENV=/opt/venv PATH=/opt/venv/bin:$PATH PIP_DISABLE_PIP_VERSION_CHECK=1
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base

RUN python3 -m venv /opt/venv \
 && pip install --no-cache-dir -q -r /tmp/req/build-requirements.txt -r /tmp/req/requirements.txt \
 && mkdir -p /work/share/templates/classic/static \
 && curl -sSfL "$NOTEBOOK_WHEEL" -o /tmp/notebook.whl \
 && python3 -c "import zipfile,sys; open('/work/share/templates/classic/static/style.css','wb').write(zipfile.ZipFile('/tmp/notebook.whl').read('notebook/static/style/style.min.css'))" \
 && rm -f /tmp/notebook.whl \
 && pip install --no-cache-dir -q --no-deps --no-build-isolation -e /work \
 && python -c "import nbconvert, sys; assert nbconvert.__file__.startswith('/work/'), nbconvert.__file__; print('nbconvert', nbconvert.__version__)" \
 && rm -rf /home/agent/.cache

WORKDIR /work

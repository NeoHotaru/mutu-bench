# BS3: sympy issue #30976 (sign inference makes Abs and sqrt return negative values for integer expressions).
# Base = 81a4fafb (master), the first parent of the merge commit ceb40713 (PR #30986).
# Python 3.11 (Debian bookworm, sympy needs >= 3.10), venv at /opt/venv, sympy installed editable from /work,
# test tools from the repo's requirements-dev.txt (the ones the test suite uses).

FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/sympy/sympy.git
ARG BASE=81a4fafbf9c60c6ef434a495aaa34a03c65118fc
RUN mkdir -p /tmp/up && cd /tmp/up && git init -q \
 && for i in 1 2 3 4 5; do git fetch -q --depth 1 "$REPO" "$BASE" && break; sleep 10; done \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git --work-tree=/export checkout -q FETCH_HEAD -- . \
 && git ls-tree -r --name-only FETCH_HEAD > /tracked.txt

FROM mutu-bench/agent
USER root
RUN mkdir -p /opt/venv && chown agent:agent /opt/venv
COPY --from=src --chown=agent:agent /export/ /work/
COPY --from=src /tracked.txt /tmp/tracked.txt
USER agent
ENV VIRTUAL_ENV=/opt/venv PATH=/opt/venv/bin:$PATH PIP_DISABLE_PIP_VERSION_CHECK=1
# sympy/release.py takes its version from git tags (sympy-*) or from sympy/_version.py, which setuptools-scm
# generates in sdists and wheels. The workspace has no tags, so that generated file is part of the base tree.
COPY _version.py /work/sympy/_version.py
USER root
RUN chown agent:agent /work/sympy/_version.py
USER agent
RUN cd /work && git init -q && git add -A \
 && git ls-files | sort > /tmp/t2 && sort /tmp/tracked.txt > /tmp/t1 \
 && comm -23 /tmp/t1 /tmp/t2 > /tmp/missing.txt \
 && echo "force-added (tracked upstream, ignored locally): $(wc -l < /tmp/missing.txt)" && cat /tmp/missing.txt \
 && if [ -s /tmp/missing.txt ]; then xargs -a /tmp/missing.txt -d '\n' git add -f --; fi \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base \
 && rm -f /tmp/t1 /tmp/t2 /tmp/missing.txt
USER root
RUN rm -f /tmp/tracked.txt
USER agent
RUN python3 -m venv /opt/venv \
 && pip install --no-cache-dir -q 'mpmath==1.4.1' 'pytest==9.2.0' 'pytest-xdist==3.8.0' 'pytest-timeout==2.4.0' \
      'hypothesis==6.170.14' 'setuptools==84.2.1' 'setuptools-scm==10.3.4' 'wheel==0.48.0' \
 && SETUPTOOLS_SCM_PRETEND_VERSION=1.15.0.dev0 pip install --no-cache-dir -q --no-deps --no-build-isolation -e /work \
 && python -c "import sympy; assert sympy.__file__.startswith('/work/'), sympy.__file__; print('sympy', sympy.__version__)" \
 && pip freeze \
 && (cd /work && python -m pytest -q -p no:cacheprovider sympy/core/tests/test_exprtools.py > /tmp/w.txt 2>&1; tail -2 /tmp/w.txt; rm -f /tmp/w.txt) \
 && find /work -name __pycache__ -prune -exec rm -rf {} + \
 && rm -rf /home/agent/.cache && cd /work && test -z "$(git status --porcelain)"
WORKDIR /work

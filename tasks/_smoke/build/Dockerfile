FROM mutu-bench/agent
USER root
RUN mkdir -p /src && printf 'def add(a, b):\n    return a - b\n' > /src/calc.py && printf 'from calc import add\n\ndef test_zero():\n    assert add(0, 0) == 0\n' > /src/test_calc.py \
 && rm -rf /work && cp -r /src /work && chown -R agent:agent /work
USER agent
RUN cd /work && git init -q && git add -A && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z git -c user.name=bench -c user.email=bench@localhost commit -q -m base
WORKDIR /work

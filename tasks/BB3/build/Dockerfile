# BB3: babel bundle of three bugs at one base.
#   1. issue #18369 (closures in a `for` loop's test/update share one binding after let -> var), PR #18371
#   2. issue #18355 (spread call checks a nullish callee before evaluating the arguments), PR #18490
#   3. issue #18512 (logical assignment and `**=` evaluate a TypeScript-wrapped member target twice), PR #18527
# Base = 2060a762 (main, 2026-10-29), the parent of the #18371 merge; #18490 and #18527 apply cleanly on it.
# Node 24 (agent image), Yarn 4.17.0 from the repo (.yarn/releases), dependencies from the repo lockfile,
# the yarn global cache kept so that `yarn install` works offline; `make build` done (lib/ + standalone).

# Stage 1: clone upstream and export the base commit without history (work-tree checkout, so files
# marked export-ignore are kept). Nothing from this stage but the exported tree and the list of
# upstream-tracked paths reaches the final image.
FROM mutu-bench/agent AS src
USER root
ARG BASE=2060a762d3cfcc8f436ea464643e2246514c0fd9
RUN git init -q /src && git -C /src remote add origin https://github.com/babel/babel.git \
 && for i in 1 2 3 4 5; do git -C /src fetch -q --depth 1 origin "${BASE}" && break; sleep 10; done \
 && git -C /src cat-file -e "${BASE}^{commit}" \
 && mkdir /export \
 && git -C /src --work-tree=/export checkout -q "${BASE}" -- . \
 && git -C /src ls-tree -r --name-only "${BASE}" > /tracked.txt

FROM mutu-bench/agent
USER root
COPY --from=src --chown=agent:agent /export/ /work/
COPY --from=src /tracked.txt /tmp/tracked.txt
USER agent
# Base commit; paths upstream tracks but the repo's .gitignore matches are added with -f.
RUN cd /work && git init -q && git add -A \
 && git ls-files > /tmp/indexed.txt \
 && sort /tmp/tracked.txt > /tmp/t1 && sort /tmp/indexed.txt > /tmp/t2 \
 && comm -23 /tmp/t1 /tmp/t2 > /tmp/missing.txt \
 && echo "force-added (tracked upstream, ignored locally): $(wc -l < /tmp/missing.txt)" && cat /tmp/missing.txt \
 && if [ -s /tmp/missing.txt ]; then xargs -a /tmp/missing.txt -d '\n' git add -f --; fi \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base \
 && rm -f /tmp/t1 /tmp/t2 /tmp/indexed.txt /tmp/missing.txt
USER root
RUN rm -f /tmp/tracked.txt
USER agent

# Dependencies from the lockfile (Yarn 4 via yarnPath). CI=true skips the husky git-hook setup of the
# root postinstall script. The global cache (~/.yarn/berry/cache) stays so a later `yarn install`
# (for example after adding a workspace dependency) works offline.
RUN cd /work && for i in 1 2 3 4 5; do \
      CI=true YARN_NETWORK_CONCURRENCY=8 YARN_HTTP_RETRY=5 yarn install --immutable && break; \
      [ $i = 5 ] && exit 1; sleep 15; done

# Full build once: every package's lib/, generated helpers, the transform-runtime dist and
# @babel/standalone (what `make bootstrap` does after installing).
RUN cd /work && make build
ENV YARN_ENABLE_NETWORK=0
WORKDIR /work

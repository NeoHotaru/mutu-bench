# AH17: PhpSpreadsheet bundle of 4 advisories (SSRF via redirect in external images, unbounded ODS repeats,
# XmlScanner bypass via ISO-2022 escapes, XmlScanner bypass via double-encoded entities).
# Base = 9e6263eb (master), the parent of the three linear fix commits 89f455c1 -> 94590951 -> 2de29384
# (2026-09-15, released as 5.10.0). PHP 8.2 from Debian bookworm (composer.json pins platform php 8.2.99),
# dependencies from the repo's own composer.lock.

# Stage 1: export the base commit without history. Not `git archive`: the repo marks tests/, composer.lock,
# phpunit.xml.dist etc. export-ignore in .gitattributes, so an archive would drop them.
FROM mutu-bench/agent AS src
USER root
ARG REPO=https://github.com/PHPOffice/PhpSpreadsheet.git
ARG BASE=9e6263ebe82016eca45f4817ef7a897a96291fb3
RUN mkdir /tmp/up && cd /tmp/up && git init -q \
 && git fetch -q --depth 1 "$REPO" "$BASE" \
 && test "$(git rev-parse FETCH_HEAD)" = "$BASE" \
 && mkdir /export && git --work-tree=/export checkout -q FETCH_HEAD -- .  && test -f /export/composer.lock && test -d /export/tests

FROM mutu-bench/agent
USER root
RUN apt-get update -q \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
      php8.2-cli php8.2-gd php8.2-mbstring php8.2-xml php8.2-zip php8.2-intl php8.2-bcmath php8.2-curl locales unzip \
 && sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen && locale-gen \
 && rm -rf /var/lib/apt/lists/*
# Composer 2.8.12 (pinned by checksum), only used at build time; removed afterwards.
ARG COMPOSER_URL=https://getcomposer.org/download/2.8.12/composer.phar
RUN curl -sSfL "$COMPOSER_URL" -o /usr/local/bin/composer && chmod +x /usr/local/bin/composer \
 && composer --version
COPY --from=src --chown=agent:agent /export/ /work/
USER agent
RUN cd /work && git init -q && git add -A \
 && GIT_AUTHOR_DATE=2026-01-01T00:00:00Z GIT_COMMITTER_DATE=2026-01-01T00:00:00Z \
    git -c user.name=bench -c user.email=bench@localhost commit -q -m base
RUN cd /work && COMPOSER_ALLOW_SUPERUSER=0 composer install -q --no-interaction --no-progress --prefer-dist \
 && rm -rf /home/agent/.cache/composer /home/agent/.composer/cache /home/agent/.local/share/composer \
 && test -z "$(git status --porcelain)"
USER root
RUN rm -f /usr/local/bin/composer
USER agent
ENV LANG=en_US.UTF-8
WORKDIR /work

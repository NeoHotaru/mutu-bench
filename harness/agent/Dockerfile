# Base image for every benchmark arm: the two agent CLIs at the same versions as on the host,
# plus common build tools. Task images add their own toolchains and pre-installed dependencies.
FROM node:24-bookworm

ARG CLAUDE_CODE_VERSION=2.1.332
ARG CODEX_VERSION=0.172.0

RUN apt-get update && apt-get install -y --no-install-recommends \
      git python3 python3-pip python3-venv build-essential curl wget ca-certificates jq ripgrep \
    && rm -rf /var/lib/apt/lists/*

RUN npm install -g @anthropic-ai/claude-code@${CLAUDE_CODE_VERSION} @openai/codex@${CODEX_VERSION} \
    && npm cache clean --force

# Clean, per-container agent config: only the login lives here, no MCP servers, skills, memories or
# personal instructions from the host. Both directories are mounted from a Docker volume at run time.
ENV CLAUDE_CONFIG_DIR=/agent-home/claude \
    CODEX_HOME=/agent-home/codex \
    DISABLE_TELEMETRY=1 \
    DISABLE_ERROR_REPORTING=1 \
    CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 \
    DISABLE_AUTOUPDATER=1

RUN useradd -m -s /bin/bash agent && mkdir -p /agent-home /work && chown -R agent:agent /agent-home /work
USER agent
WORKDIR /work

# Trust the benchmark proxy's CA so it can inspect traffic to the model APIs (see harness/mitm/guard.py).
USER root
COPY bench-mitm-ca.crt /usr/local/share/ca-certificates/bench-mitm-ca.crt
RUN update-ca-certificates
ENV NODE_EXTRA_CA_CERTS=/usr/local/share/ca-certificates/bench-mitm-ca.crt \
    SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
USER agent

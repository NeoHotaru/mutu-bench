# Screen recorder for MutuCode runs: joins the run container's network namespace (--network container:<run>),
# screenshots the canvas every 10 s into /frames, and encodes the time-lapse afterwards. The agent never sees it.
FROM node:24-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg fonts-noto-cjk && rm -rf /var/lib/apt/lists/*
WORKDIR /rec
RUN npm init -y >/dev/null && npm install playwright@1.65.2 && npx playwright install --with-deps chromium && npm cache clean --force
COPY record.mjs /rec/record.mjs
CMD ["node", "/rec/record.mjs"]

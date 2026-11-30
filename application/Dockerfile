# Multi-stage build: install dependencies with full devDependencies in a
# builder stage (not strictly required for a plain Node app, but keeps the
# pattern consistent/extensible), then copy only what's needed into a slim,
# non-root runtime image.

FROM node:24-alpine AS builder
WORKDIR /app
COPY package.json package-lock.json* ./
RUN npm install --omit=dev

FROM node:24-alpine AS runtime
ENV NODE_ENV=production
WORKDIR /app

# Run as a non-root user with an explicit numeric UID/GID (rather than a
# named user) so Kubernetes can verify runAsNonRoot statically from the
# image metadata, without needing to resolve the user at runtime. 10001 is
# used (rather than 1000) to avoid colliding with the base image's existing
# "node" user/group.
RUN addgroup -g 10001 -S app && adduser -u 10001 -S app -G app

COPY --from=builder /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src
COPY db ./db

# Remove the npm CLI (and its bundled dependencies) from the runtime image:
# it is never invoked at runtime (the container only runs `node
# src/server.js`), and its vendored dependencies otherwise show up in image
# vulnerability scans despite being unreachable application attack surface.
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx

USER app

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD node -e "require('http').get('http://127.0.0.1:' + (process.env.PORT || 3000) + '/healthz', (r) => process.exit(r.statusCode === 200 ? 0 : 1)).on('error', () => process.exit(1))"

CMD ["node", "src/server.js"]

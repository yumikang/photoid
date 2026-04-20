# syntax=docker/dockerfile:1.7
#
# Deterministic two-stage build.
#   • `npm ci` (not `install`) respects package-lock.json and fails hard
#     if it drifts — required for reproducible images.
#   • Runtime stage reinstalls with --omit=dev instead of copying and
#     pruning node_modules; this is smaller and eliminates phantom
#     devDependencies left over from `prune`.
#
# External services required at runtime:
#   • Redis (REDIS_URL) — quota counters. See src/services/redis.ts.
#     Falls back to fail-open if unavailable; set QUOTA_FAIL_MODE=closed
#     for strict billing.

# ---------- builder ----------
FROM node:22-alpine AS builder
WORKDIR /app

# Install deps (cached layer) — lockfile must be present.
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

COPY tsconfig.json ./
COPY src ./src
RUN npm run build

# ---------- runtime ----------
FROM node:22-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production

# Non-root user
RUN addgroup -S app && adduser -S app -G app

# Install only production deps against the same lockfile.
COPY --chown=app:app package.json package-lock.json ./
RUN npm ci --omit=dev --no-audit --no-fund && npm cache clean --force

COPY --from=builder --chown=app:app /app/dist ./dist

USER app
EXPOSE 8080

# Fastify binds to 0.0.0.0 by default (see config.ts)
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+ (process.env.PORT||8080) +'/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["node", "dist/server.js"]

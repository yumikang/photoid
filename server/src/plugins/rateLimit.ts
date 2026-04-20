import type { FastifyInstance, FastifyRequest } from "fastify";
import rateLimit from "@fastify/rate-limit";
import { config } from "../config.js";
import { errorBody } from "../types.js";

/**
 * Device-ID keyed rate limit.
 *
 * Free tier: `FREE_HOURLY_QUOTA` requests per hour, keyed by the
 * `X-Device-Id` header (falling back to IP so unauthenticated probes
 * cannot bypass the limit by omitting the header).
 *
 * Only mounted on mutating routes; /health and /quota are read-only.
 */
export async function registerRateLimit(app: FastifyInstance): Promise<void> {
  await app.register(rateLimit, {
    global: false, // opt-in per-route via `config.rateLimit`
    max: config.FREE_HOURLY_QUOTA,
    timeWindow: "1 hour",
    keyGenerator: (req: FastifyRequest) => {
      const deviceId = req.headers["x-device-id"];
      if (typeof deviceId === "string" && deviceId.length > 0) {
        return `dev:${deviceId}`;
      }
      return `ip:${req.ip}`;
    },
    errorResponseBuilder: (_req, context) => ({
      ...errorBody(
        "RATE_LIMITED",
        `Too many requests. Limit: ${context.max} per ${context.after}.`,
      ),
      retry_after_seconds: Math.ceil(context.ttl / 1000),
    }),
  });
}

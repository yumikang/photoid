import type { FastifyInstance, FastifyRequest } from "fastify";
import { readQuota } from "../services/quota.js";
import { errorBody, type QuotaResponse } from "../types.js";

/**
 * GET /api/v1/quota
 *
 * Read-only view into the Redis-backed hourly counter. Does NOT
 * increment — increments happen on the actual /remove-background call
 * via services/quota.ts#checkAndIncrement.
 *
 * On Redis failure: follows QUOTA_FAIL_MODE (fail-open by default).
 * Response shape is preserved for existing clients:
 *   { device_id, limit, remaining, resets_at }
 */
export async function registerQuotaRoute(app: FastifyInstance): Promise<void> {
  app.get("/api/v1/quota", async (req: FastifyRequest, reply) => {
    const deviceId = req.headers["x-device-id"];
    if (typeof deviceId !== "string" || deviceId.length === 0) {
      return reply
        .code(400)
        .send(errorBody("MISSING_DEVICE_ID", "X-Device-Id header is required"));
    }

    const q = await readQuota(deviceId);
    const body: QuotaResponse = {
      device_id: deviceId,
      limit: q.limit,
      remaining: q.remaining,
      resets_at: q.resetsAt,
    };
    return body;
  });
}

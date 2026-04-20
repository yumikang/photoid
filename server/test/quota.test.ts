import { afterAll, beforeAll, describe, expect, it } from "vitest";

// Env MUST be set before any transitive import of src/config.ts.
// We point Redis at a dead port to force connection failures and
// exercise the fail-open path without needing a real server.
process.env.GEMINI_API_KEY ??= "test-key";
process.env.NODE_ENV ??= "test";
process.env.LOG_LEVEL ??= "silent";
process.env.REDIS_URL = "redis://127.0.0.1:1";
process.env.QUOTA_FAIL_MODE = "open";
process.env.QUOTA_PER_HOUR = "20";

import type { FastifyInstance } from "fastify";

describe("GET /api/v1/quota (Redis unavailable → fail-open)", () => {
  let app: FastifyInstance;

  beforeAll(async () => {
    const { buildServer } = await import("../src/server.js");
    app = await buildServer();
    await app.ready();
  });

  afterAll(async () => {
    await app.close();
  });

  it("returns 200 with full quota when Redis is unreachable", async () => {
    const res = await app.inject({
      method: "GET",
      url: "/api/v1/quota",
      headers: { "x-device-id": "smoke-device" },
    });

    expect(res.statusCode).toBe(200);
    const body = res.json() as {
      device_id: string;
      limit: number;
      remaining: number;
      resets_at: string;
    };

    expect(body.device_id).toBe("smoke-device");
    expect(body.limit).toBe(20);
    // fail-open returns the full allowance — availability > exactness.
    expect(body.remaining).toBe(20);
    // ISO-8601 with trailing Z (UTC).
    expect(body.resets_at).toMatch(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/);
    // Reset must be in the future (current hour + 1 boundary).
    expect(new Date(body.resets_at).getTime()).toBeGreaterThan(Date.now());
  });

  it("still 400s when X-Device-Id is missing", async () => {
    const res = await app.inject({ method: "GET", url: "/api/v1/quota" });
    expect(res.statusCode).toBe(400);
    const body = res.json() as { error: { code: string } };
    expect(body.error.code).toBe("MISSING_DEVICE_ID");
  });
});

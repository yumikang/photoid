import { afterAll, beforeAll, describe, expect, it } from "vitest";

// Provide a dummy key before importing the app — config.ts validates env on load.
// NOTE: ESM static imports are hoisted, so env vars MUST be set here (top-level,
// before the dynamic import inside beforeAll) and the server module MUST be
// loaded via dynamic import() so these assignments take effect first.
process.env.GEMINI_API_KEY ??= "test-key";
process.env.NODE_ENV ??= "test";
process.env.LOG_LEVEL ??= "silent";

import type { FastifyInstance } from "fastify";

describe("GET /health", () => {
  let app: FastifyInstance;

  beforeAll(async () => {
    const { buildServer } = await import("../src/server.js");
    app = await buildServer();
    await app.ready();
  });

  afterAll(async () => {
    await app.close();
  });

  it("returns 200 with service metadata", async () => {
    const res = await app.inject({ method: "GET", url: "/health" });
    expect(res.statusCode).toBe(200);
    const body = res.json() as Record<string, unknown>;
    expect(body.status).toBe("ok");
    expect(body.service).toBe("photoid-api");
    expect(typeof body.uptime_s).toBe("number");
    expect(body.model).toMatch(/flash-image/);
  });

  it("returns 400 on quota without device id", async () => {
    const res = await app.inject({
      method: "GET",
      url: "/api/v1/quota",
    });
    expect(res.statusCode).toBe(400);
    const body = res.json() as { error: { code: string } };
    expect(body.error.code).toBe("MISSING_DEVICE_ID");
  });

  it("returns 501 on face-detect stub", async () => {
    const res = await app.inject({
      method: "POST",
      url: "/api/v1/face-detect",
      payload: {},
    });
    expect(res.statusCode).toBe(501);
  });
});

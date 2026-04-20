import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";

process.env.GEMINI_API_KEY ??= "test-key";
process.env.NODE_ENV ??= "test";
process.env.LOG_LEVEL ??= "silent";

import type { FastifyInstance } from "fastify";

const checkAndIncrementMock = vi.fn();
const removeBackgroundMock = vi.fn();

vi.mock("../src/services/quota.js", async () => {
  const actual = await vi.importActual<typeof import("../src/services/quota.js")>(
    "../src/services/quota.js",
  );
  return {
    ...actual,
    checkAndIncrement: checkAndIncrementMock,
  };
});

vi.mock("../src/services/gemini.js", async () => {
  const actual = await vi.importActual<typeof import("../src/services/gemini.js")>(
    "../src/services/gemini.js",
  );
  return {
    ...actual,
    removeBackground: removeBackgroundMock,
  };
});

// Minimal but valid PNG signature + IHDR padding so magic-byte sniffing
// accepts it. The server never decodes pixels; only the header matters.
const PNG_BUFFER = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const PNG_BASE64 = PNG_BUFFER.toString("base64");

function buildMultipart(
  fields: Array<[string, string]>,
  file: { name: string; filename: string; contentType: string; buf: Buffer },
): { payload: Buffer; contentType: string } {
  const boundary = "----photoidtest" + Math.random().toString(16).slice(2);
  const CRLF = "\r\n";
  const chunks: Buffer[] = [];
  for (const [name, value] of fields) {
    chunks.push(
      Buffer.from(
        `--${boundary}${CRLF}Content-Disposition: form-data; name="${name}"${CRLF}${CRLF}${value}${CRLF}`,
      ),
    );
  }
  chunks.push(
    Buffer.from(
      `--${boundary}${CRLF}Content-Disposition: form-data; name="${file.name}"; filename="${file.filename}"${CRLF}Content-Type: ${file.contentType}${CRLF}${CRLF}`,
    ),
  );
  chunks.push(file.buf);
  chunks.push(Buffer.from(`${CRLF}--${boundary}--${CRLF}`));
  return {
    payload: Buffer.concat(chunks),
    contentType: `multipart/form-data; boundary=${boundary}`,
  };
}

describe("POST /api/v1/remove-background", () => {
  let app: FastifyInstance;

  beforeAll(async () => {
    const { buildServer } = await import("../src/server.js");
    app = await buildServer();
    await app.ready();
  });

  afterAll(async () => {
    await app.close();
  });

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("returns PNG bytes when the client requests image/png", async () => {
    checkAndIncrementMock.mockResolvedValue({
      allowed: true,
      limit: 20,
      remaining: 19,
      resetsAt: "2026-04-17T01:00:00.000Z",
    });
    removeBackgroundMock.mockResolvedValue({
      imageBase64: "mock-result-base64",
      mimeType: "image/png",
      latencyMs: 42,
    });

    const res = await app.inject({
      method: "POST",
      url: "/api/v1/remove-background",
      headers: {
        "content-type": "application/json",
        accept: "image/png",
      },
      payload: {
        device_id: "device-123",
        image: PNG_BASE64,
      },
    });

    expect(res.statusCode).toBe(200);
    expect(res.headers["content-type"]).toContain("image/png");
    expect(res.headers["x-ratelimit-limit"]).toBe("20");
    expect(res.headers["x-ratelimit-remaining"]).toBe("19");
    expect(res.headers["x-ratelimit-reset"]).toBe("2026-04-17T01:00:00.000Z");
    expect(res.headers["x-photo-operation"]).toBe("remove_background");
    expect(typeof res.headers["x-request-id"]).toBe("string");
    expect(Number(res.headers["x-processing-time-ms"])).toBeGreaterThanOrEqual(0);
    expect(res.rawPayload.length).toBeGreaterThan(0);
    // Body must be raw bytes (decoded base64), not the base64 string.
    expect(res.rawPayload.equals(Buffer.from("mock-result-base64", "base64"))).toBe(true);
    expect(removeBackgroundMock).toHaveBeenCalledWith(
      PNG_BASE64,
      "image/png",
      expect.any(String),
      expect.any(Object),
    );
  });

  it("returns the wrapped JSON contract when image/png is not requested", async () => {
    checkAndIncrementMock.mockResolvedValue({
      allowed: true,
      limit: 20,
      remaining: 19,
      resetsAt: "2026-04-17T01:00:00.000Z",
    });
    removeBackgroundMock.mockResolvedValue({
      imageBase64: "mock-result-base64",
      mimeType: "image/png",
      latencyMs: 42,
    });

    const res = await app.inject({
      method: "POST",
      url: "/api/v1/remove-background",
      headers: { "content-type": "application/json" },
      payload: {
        device_id: "device-123",
        image: PNG_BASE64,
      },
    });

    expect(res.statusCode).toBe(200);
    const body = res.json() as {
      success: boolean;
      data: { operation: string; image_base64: string; mime_type: string };
      error: null;
      meta: { request_id: string; processing_time_ms: number };
      image: string;
      processing_time_ms: number;
    };
    expect(body).toMatchObject({
      success: true,
      error: null,
      data: {
        operation: "remove_background",
        image_base64: "mock-result-base64",
        mime_type: "image/png",
      },
      image: "mock-result-base64",
    });
    expect(body.meta.request_id).toBe(res.headers["x-request-id"]);
    expect(body.meta.processing_time_ms).toBe(body.processing_time_ms);
  });

  it("accepts multipart uploads with bg_color/preset/retouch_level and forwards them to Gemini", async () => {
    checkAndIncrementMock.mockResolvedValue({
      allowed: true,
      limit: 20,
      remaining: 19,
      resetsAt: "2026-04-17T01:00:00.000Z",
    });
    removeBackgroundMock.mockResolvedValue({
      imageBase64: "mock-result-base64",
      mimeType: "image/png",
      latencyMs: 42,
    });

    const { payload, contentType } = buildMultipart(
      [
        ["bg_color", "#FFFFFF"],
        ["preset", "id_md"],
        ["retouch_level", "light"],
        // Bogus values must be silently ignored rather than reaching the prompt.
        ["not_a_field", "ignored"],
      ],
      {
        name: "image",
        filename: "portrait.png",
        contentType: "image/png",
        buf: PNG_BUFFER,
      },
    );

    const res = await app.inject({
      method: "POST",
      url: "/api/v1/remove-background",
      headers: {
        "content-type": contentType,
        accept: "image/png",
        "x-device-id": "device-multipart",
      },
      payload,
    });

    expect(res.statusCode).toBe(200);
    expect(res.headers["content-type"]).toContain("image/png");
    expect(removeBackgroundMock).toHaveBeenCalledTimes(1);
    const [, , , opts] = removeBackgroundMock.mock.calls[0]!;
    expect(opts).toEqual({
      bgColor: "#FFFFFF",
      preset: "id_md",
      retouchLevel: "light",
    });
  });

  it.each([
    "kr_passport",
    "kr_id",
    "kr_half",
    "kr_businesscard",
    "jp_passport",
    "jp_visa",
    "jp_mynumber",
    "jp_resume",
    "jp_businesscard",
  ])("accepts product-specific preset %s and forwards it to Gemini", async (preset) => {
    checkAndIncrementMock.mockResolvedValue({
      allowed: true,
      limit: 20,
      remaining: 19,
      resetsAt: "2026-04-17T01:00:00.000Z",
    });
    removeBackgroundMock.mockResolvedValue({
      imageBase64: "mock-result-base64",
      mimeType: "image/png",
      latencyMs: 42,
    });

    const res = await app.inject({
      method: "POST",
      url: "/api/v1/remove-background",
      headers: { "content-type": "application/json" },
      payload: {
        device_id: "device-123",
        image: PNG_BASE64,
        preset,
      },
    });

    expect(res.statusCode).toBe(200);
    expect(removeBackgroundMock).toHaveBeenCalledTimes(1);
    const [, , , opts] = removeBackgroundMock.mock.calls[0]!;
    expect(opts).toEqual({ preset });
  });

  it("silently drops invalid bg_color / preset values to keep the prompt clean", async () => {
    checkAndIncrementMock.mockResolvedValue({
      allowed: true,
      limit: 20,
      remaining: 19,
      resetsAt: "2026-04-17T01:00:00.000Z",
    });
    removeBackgroundMock.mockResolvedValue({
      imageBase64: "mock-result-base64",
      mimeType: "image/png",
      latencyMs: 42,
    });

    const res = await app.inject({
      method: "POST",
      url: "/api/v1/remove-background",
      headers: { "content-type": "application/json" },
      payload: {
        device_id: "device-123",
        image: PNG_BASE64,
        bg_color: "not-a-hex",
        preset: "id_xl", // unknown preset
      },
    });

    expect(res.statusCode).toBe(200);
    expect(removeBackgroundMock).toHaveBeenCalledTimes(1);
    const [, , , opts] = removeBackgroundMock.mock.calls[0]!;
    expect(opts).toEqual({}); // all invalid -> dropped
  });

  it("returns retry-after when quota is exceeded", async () => {
    const resetAt = new Date(Date.now() + 65_000).toISOString();
    checkAndIncrementMock.mockResolvedValue({
      allowed: false,
      limit: 20,
      remaining: 0,
      resetsAt: resetAt,
    });

    const res = await app.inject({
      method: "POST",
      url: "/api/v1/remove-background",
      headers: { "content-type": "application/json" },
      payload: {
        device_id: "device-123",
        image: PNG_BASE64,
      },
    });

    expect(res.statusCode).toBe(429);
    expect(res.headers["x-ratelimit-limit"]).toBe("20");
    expect(res.headers["x-ratelimit-remaining"]).toBe("0");
    expect(res.headers["x-ratelimit-reset"]).toBe(resetAt);
    expect(Number(res.headers["retry-after"])).toBeGreaterThanOrEqual(1);
    expect(removeBackgroundMock).not.toHaveBeenCalled();

    const body = res.json() as { error: { code: string } };
    expect(body.error.code).toBe("QUOTA_EXCEEDED");
  });

  it("maps upstream timeouts to 504 with stable headers", async () => {
    checkAndIncrementMock.mockResolvedValue({
      allowed: true,
      limit: 20,
      remaining: 18,
      resetsAt: "2026-04-17T01:00:00.000Z",
    });
    const { GeminiTimeoutError } = await import("../src/services/gemini.js");
    removeBackgroundMock.mockRejectedValue(new GeminiTimeoutError(30_000));

    const res = await app.inject({
      method: "POST",
      url: "/api/v1/remove-background",
      headers: { "content-type": "application/json" },
      payload: {
        device_id: "device-123",
        image: PNG_BASE64,
      },
    });

    expect(res.statusCode).toBe(504);
    expect(res.headers["x-ratelimit-limit"]).toBe("20");
    expect(res.headers["x-ratelimit-remaining"]).toBe("18");
    expect(res.headers["x-photo-operation"]).toBe("remove_background");
    expect(typeof res.headers["x-request-id"]).toBe("string");
    expect(Number(res.headers["x-processing-time-ms"])).toBeGreaterThanOrEqual(0);

    const body = res.json() as { error: { code: string; message: string } };
    expect(body.error.code).toBe("UPSTREAM_TIMEOUT");
    expect(body.error.message).toContain("30000ms");
  });
});

describe("buildRetouchPrompt", () => {
  it("includes IDENTITY LOCK and FORBIDDEN guardrails with bg_color baked in", async () => {
    const { buildRetouchPrompt } = await import("../src/services/gemini.js");
    const prompt = buildRetouchPrompt({
      bgColor: "#B3D9FF",
      preset: "id_lg",
      retouchLevel: "medium",
    });
    expect(prompt).toContain("IDENTITY LOCK");
    expect(prompt).toContain("EDITS FORBIDDEN");
    expect(prompt).toContain("#B3D9FF");
    expect(prompt).toContain("id_lg");
    // Forbidden list is present verbatim (sanity-check the guardrail survived edits).
    expect(prompt.toLowerCase()).toContain("do not apply makeup");
    expect(prompt.toLowerCase()).toContain("do not add watermarks");
  });

  it("falls back to transparent-PNG directive when bg_color is absent", async () => {
    const { buildRetouchPrompt } = await import("../src/services/gemini.js");
    const prompt = buildRetouchPrompt({});
    expect(prompt.toLowerCase()).toContain("transparent png");
  });

  it("emits product-specific framing hints for product preset keys", async () => {
    const { buildRetouchPrompt } = await import("../src/services/gemini.js");
    const passport = buildRetouchPrompt({ preset: "kr_passport" });
    expect(passport).toContain("kr_passport");
    expect(passport.toLowerCase()).toContain("passport");
    expect(passport).toMatch(/70-80% of frame height/);

    const card = buildRetouchPrompt({ preset: "jp_businesscard" });
    expect(card).toContain("jp_businesscard");
    expect(card.toLowerCase()).toContain("business-card");
    expect(card.toLowerCase()).toContain("shoulders");

    // Generic fallback for legacy abstract tiers.
    const legacy = buildRetouchPrompt({ preset: "id_md" });
    expect(legacy).toContain("id_md");
    expect(legacy.toLowerCase()).toContain("id/passport style headshot");
  });
});

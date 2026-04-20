import { createHash } from "node:crypto";
import type { FastifyInstance, FastifyReply, FastifyRequest } from "fastify";
import { z } from "zod";
import { config } from "../config.js";
import {
  GeminiNoImageError,
  GeminiTimeoutError,
  GeminiUpstreamError,
  removeBackground,
  type RetouchLevel,
  type RetouchOptions,
} from "../services/gemini.js";
import { checkAndIncrement, type QuotaCheck } from "../services/quota.js";
import {
  errorBody,
  type PortraitOperation,
  type RemoveBackgroundResponse,
} from "../types.js";

const ALLOWED_MIME = new Set(["image/png", "image/jpeg", "image/webp"]);
const DEFAULT_OPERATION: PortraitOperation = "remove_background";

// Accept "#RGB" / "#RRGGBB" shorthand; anything else is ignored so a
// malformed bg_color never poisons the prompt.
const HEX_COLOR = /^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/;
// Whitelist of preset keys the app may send. Kept in sync with
// `kSupportedPresets` in `app/lib/src/features/editor/models/photo_preset.dart`
// — the app is the source of truth. Legacy `id_sm` / `id_md` / `id_lg` keys
// stay for backwards compatibility with older clients / internal tooling.
const PRESET_VALUES = new Set([
  // Legacy abstract size tiers.
  "id_sm",
  "id_md",
  "id_lg",
  // Korea.
  "kr_passport",
  "kr_id",
  "kr_half",
  "kr_businesscard",
  // Japan.
  "jp_passport",
  "jp_visa",
  "jp_mynumber",
  "jp_resume",
  "jp_businesscard",
]);
const RETOUCH_LEVELS = new Set<RetouchLevel>(["light", "medium", "korean"]);

const JsonBodySchema = z.object({
  device_id: z.string().min(1).max(128),
  image: z.string().min(1), // base64, validated below
  format: z.enum(["png", "jpeg"]).optional(),
  bg_color: z.string().optional(),
  preset: z.string().optional(),
  retouch_level: z.enum(["light", "medium", "korean"]).optional(),
});

function processingTimeMs(started: number): number {
  return Date.now() - started;
}

function applyQuotaHeaders(reply: FastifyReply, quota: QuotaCheck): void {
  reply
    .header("x-ratelimit-limit", String(quota.limit))
    .header("x-ratelimit-remaining", String(quota.remaining))
    .header("x-ratelimit-reset", quota.resetsAt);
}

function applyResponseHeaders(
  reply: FastifyReply,
  req: FastifyRequest,
  started: number,
  operation: PortraitOperation,
): number {
  const elapsed = processingTimeMs(started);
  reply
    .header("x-request-id", req.id)
    .header("x-processing-time-ms", String(elapsed))
    .header("x-photo-operation", operation);
  return elapsed;
}

function retryAfterSeconds(resetsAt: string): number {
  const deltaMs = new Date(resetsAt).getTime() - Date.now();
  return Math.max(0, Math.ceil(deltaMs / 1000));
}

/**
 * Non-reversible 12-char SHA-256 prefix of the raw device id. We never
 * log the original value — it is a stable client identifier and should
 * be treated like a low-sensitivity user id.
 */
function hashDeviceId(id: string): string {
  return createHash("sha256").update(id).digest("hex").slice(0, 12);
}

function decodeBase64(input: string, maxBytes: number): Buffer {
  // Strip optional data-URI prefix.
  const stripped = input.startsWith("data:")
    ? input.slice(input.indexOf(",") + 1)
    : input;
  // Buffer.from tolerates whitespace; length check first (base64 ~= bytes*4/3).
  if (stripped.length * 0.75 > maxBytes + 1024) {
    throw new PayloadTooLargeError(maxBytes);
  }
  const buf = Buffer.from(stripped, "base64");
  if (buf.length > maxBytes) {
    throw new PayloadTooLargeError(maxBytes);
  }
  if (buf.length === 0) {
    throw new BadImageError("base64 decoded to 0 bytes");
  }
  return buf;
}

class PayloadTooLargeError extends Error {
  constructor(max: number) {
    super(`image exceeds ${max} bytes`);
    this.name = "PayloadTooLargeError";
  }
}
class BadImageError extends Error {
  constructor(msg: string) {
    super(msg);
    this.name = "BadImageError";
  }
}

/** Sniff MIME from magic bytes. Rejects anything that isn't a known image. */
function sniffMime(buf: Buffer): string {
  if (buf.length >= 8 && buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47) {
    return "image/png";
  }
  if (buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) {
    return "image/jpeg";
  }
  if (
    buf.length >= 12 &&
    buf.toString("ascii", 0, 4) === "RIFF" &&
    buf.toString("ascii", 8, 12) === "WEBP"
  ) {
    return "image/webp";
  }
  throw new BadImageError("unsupported image format (expected PNG/JPEG/WebP)");
}

/** Normalize optional retouch fields from untrusted input into typed opts. */
function normalizeOptions(raw: {
  bg_color?: string;
  preset?: string;
  retouch_level?: string;
}): RetouchOptions {
  const opts: RetouchOptions = {};
  if (raw.bg_color && HEX_COLOR.test(raw.bg_color)) {
    opts.bgColor = raw.bg_color.toUpperCase();
  }
  if (raw.preset && PRESET_VALUES.has(raw.preset)) {
    opts.preset = raw.preset;
  }
  if (raw.retouch_level && RETOUCH_LEVELS.has(raw.retouch_level as RetouchLevel)) {
    opts.retouchLevel = raw.retouch_level as RetouchLevel;
  }
  return opts;
}

async function handleRemoveBackground(
  req: FastifyRequest,
  reply: FastifyReply,
): Promise<RemoveBackgroundResponse | undefined> {
  const contentType = req.headers["content-type"] ?? "";
  const accept = typeof req.headers.accept === "string" ? req.headers.accept : "";
  const started = Date.now();

  let imageBuf: Buffer;
  let deviceId: string;
  let retouchOptions: RetouchOptions = {};

  // ---- Input: multipart/form-data OR JSON(base64) ----
  if (contentType.startsWith("multipart/form-data")) {
    const headerDeviceId = req.headers["x-device-id"];
    if (typeof headerDeviceId !== "string" || !headerDeviceId) {
      reply
        .code(400)
        .send(errorBody("MISSING_DEVICE_ID", "X-Device-Id header required for multipart"));
      return;
    }
    deviceId = headerDeviceId;

    // Drain the multipart stream ONCE; collect the file part and any
    // scalar fields we care about. We can't call req.file() and then
    // also iterate fields — they share the same async iterator.
    let file: Awaited<ReturnType<FastifyRequest["file"]>> | null = null;
    const fields: Record<string, string> = {};
    for await (const part of req.parts({ limits: { fileSize: config.MAX_IMAGE_BYTES } })) {
      if (part.type === "file" && !file) {
        file = part;
        imageBuf = await part.toBuffer();
        continue;
      }
      if (part.type === "field" && typeof part.value === "string") {
        fields[part.fieldname] = part.value;
      }
    }
    if (!file) {
      reply.code(400).send(errorBody("BAD_REQUEST", "no file part in multipart body"));
      return;
    }
    imageBuf ??= Buffer.alloc(0);
    if (imageBuf.length === 0) {
      reply.code(400).send(errorBody("BAD_REQUEST", "empty file part"));
      return;
    }
    if (imageBuf.length > config.MAX_IMAGE_BYTES) {
      reply
        .code(413)
        .send(errorBody("PAYLOAD_TOO_LARGE", `max ${config.MAX_IMAGE_BYTES} bytes`));
      return;
    }
    retouchOptions = normalizeOptions({
      bg_color: fields.bg_color,
      preset: fields.preset,
      retouch_level: fields.retouch_level,
    });
  } else {
    // JSON path
    const parsed = JsonBodySchema.safeParse(req.body);
    if (!parsed.success) {
      reply
        .code(400)
        .send(errorBody("BAD_REQUEST", parsed.error.issues.map((i) => i.message).join("; ")));
      return;
    }
    deviceId = parsed.data.device_id;
    try {
      imageBuf = decodeBase64(parsed.data.image, config.MAX_IMAGE_BYTES);
    } catch (err) {
      if (err instanceof PayloadTooLargeError) {
        reply.code(413).send(errorBody("PAYLOAD_TOO_LARGE", err.message));
        return;
      }
      reply
        .code(400)
        .send(errorBody("BAD_REQUEST", err instanceof Error ? err.message : "invalid image"));
      return;
    }
    retouchOptions = normalizeOptions({
      bg_color: parsed.data.bg_color,
      preset: parsed.data.preset,
      retouch_level: parsed.data.retouch_level,
    });
  }

  // Derived AFTER deviceId is known. Never log the raw value.
  const deviceHash = hashDeviceId(deviceId);

  // ---- Content sniffing (don't trust client-declared MIME) ----
  let mime: string;
  try {
    mime = sniffMime(imageBuf);
  } catch (err) {
    reply
      .code(415)
      .send(
        errorBody(
          "UNSUPPORTED_MEDIA_TYPE",
          err instanceof Error ? err.message : "unsupported format",
        ),
      );
    return;
  }
  if (!ALLOWED_MIME.has(mime)) {
    reply.code(415).send(errorBody("UNSUPPORTED_MEDIA_TYPE", `mime=${mime}`));
    return;
  }

  // ---- Quota (Redis, atomic INCR+EXPIRE via Lua) ----
  // Increment up-front so that a concurrent burst from one device can't
  // all slip through between Gemini call and the old post-hoc increment.
  const quota = await checkAndIncrement(deviceId);
  applyQuotaHeaders(reply, quota);
  if (!quota.allowed) {
    reply
      .code(429)
      .header("retry-after", String(retryAfterSeconds(quota.resetsAt)));
    applyResponseHeaders(reply, req, started, DEFAULT_OPERATION);
    reply
      .send(
        errorBody(
          "QUOTA_EXCEEDED",
          `hourly quota of ${quota.limit} reached; resets at ${quota.resetsAt}`,
        ),
      );
    return;
  }

  // ---- Call Gemini ----
  try {
    const result = await removeBackground(
      imageBuf.toString("base64"),
      mime,
      req.id,
      retouchOptions,
    );

    req.log.info(
      {
        deviceHash,
        inputBytes: imageBuf.length,
        outputBytes: Math.round((result.imageBase64.length * 3) / 4),
        upstreamMs: result.latencyMs,
        totalMs: processingTimeMs(started),
        bgColor: retouchOptions.bgColor,
        preset: retouchOptions.preset,
        retouchLevel: retouchOptions.retouchLevel,
      },
      "remove-background ok",
    );

    const elapsed = applyResponseHeaders(reply, req, started, DEFAULT_OPERATION);
    if (accept.includes("image/png")) {
      reply
        .code(200)
        .type(result.mimeType)
        .send(Buffer.from(result.imageBase64, "base64"));
      return;
    }

    return {
      success: true,
      data: {
        operation: DEFAULT_OPERATION,
        image_base64: result.imageBase64,
        mime_type: result.mimeType,
      },
      error: null,
      meta: {
        request_id: req.id,
        processing_time_ms: elapsed,
      },
      image: result.imageBase64,
      processing_time_ms: elapsed,
    };
  } catch (err) {
    if (err instanceof GeminiTimeoutError) {
      applyResponseHeaders(reply, req, started, DEFAULT_OPERATION);
      reply.code(504).send(errorBody("UPSTREAM_TIMEOUT", err.message));
      return;
    }
    if (err instanceof GeminiNoImageError) {
      applyResponseHeaders(reply, req, started, DEFAULT_OPERATION);
      reply.code(502).send(errorBody("NO_IMAGE_IN_RESPONSE", err.message));
      return;
    }
    if (err instanceof GeminiUpstreamError) {
      applyResponseHeaders(reply, req, started, DEFAULT_OPERATION);
      reply.code(502).send(errorBody("UPSTREAM_ERROR", err.message));
      return;
    }
    req.log.error({ err, deviceHash }, "remove-background unexpected");
    applyResponseHeaders(reply, req, started, DEFAULT_OPERATION);
    reply.code(500).send(errorBody("INTERNAL_ERROR", "unexpected error"));
    return;
  }
}

export async function registerRemoveBackgroundRoute(
  app: FastifyInstance,
): Promise<void> {
  app.post(
    "/api/v1/remove-background",
    {
      config: {
        rateLimit: {
          max: config.FREE_HOURLY_QUOTA,
          timeWindow: "1 hour",
        },
      },
      bodyLimit: config.MAX_IMAGE_BYTES + 1024 * 1024, // base64 overhead
    },
    handleRemoveBackground,
  );
}

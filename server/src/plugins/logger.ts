import { createHash } from "node:crypto";
import pino, { type LoggerOptions } from "pino";
import { config } from "../config.js";

/**
 * Structured logger. Never log image bytes — redact aggressively.
 * Only request metadata (id, method, url, deviceHash, latency) is allowed.
 *
 * We never log the raw `x-device-id` header value: it's a stable client
 * identifier and should be treated as low-sensitivity PII. The `req`
 * serializer emits `deviceHash` (12-char sha256 prefix) instead, which
 * is enough to correlate requests without being reversible.
 */
function hashHeader(v: unknown): string | undefined {
  if (typeof v !== "string" || !v) return undefined;
  return createHash("sha256").update(v).digest("hex").slice(0, 12);
}

export function buildLoggerOptions(): LoggerOptions {
  const base: LoggerOptions = {
    level: config.LOG_LEVEL,
    base: { svc: "photoid-api" },
    redact: {
      paths: [
        "req.headers.authorization",
        "req.headers.cookie",
        'req.headers["x-api-key"]',
        'req.headers["x-device-id"]',
        "body.image",
        "image",
        "res.body.image",
      ],
      censor: "[REDACTED]",
    },
    serializers: {
      req(req) {
        return {
          id: req.id,
          method: req.method,
          url: req.url,
          deviceHash: hashHeader(req.headers?.["x-device-id"]),
          remoteAddress: req.ip,
        };
      },
      res(res) {
        return { statusCode: res.statusCode };
      },
    },
  };

  if (config.NODE_ENV === "development") {
    return {
      ...base,
      transport: {
        target: "pino-pretty",
        options: { colorize: true, singleLine: true, translateTime: "HH:MM:ss" },
      },
    };
  }
  return base;
}

export const logger = pino(buildLoggerOptions());

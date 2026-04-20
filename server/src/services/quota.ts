import { createHash } from "node:crypto";
import { config } from "../config.js";
import { logger } from "../plugins/logger.js";
import { getRedis } from "./redis.js";

/** Non-reversible 12-char sha256 prefix; never log raw deviceId. */
function hashDeviceId(id: string): string {
  return createHash("sha256").update(id).digest("hex").slice(0, 12);
}

/**
 * Hourly per-device quota backed by Redis.
 *
 * Bucket key: `quota:{deviceId}:{YYYY-MM-DD-HH}` (UTC).
 *   Using a discrete hour bucket means we never race between INCR and
 *   EXPIRE for the *first* write: the key's TTL is a property of the
 *   bucket, not of the count.
 *
 * Atomicity: we use a tiny Lua script that does INCR then — only on the
 *   first increment in the bucket — EXPIRE. This avoids the classic
 *   "INCR succeeded but EXPIRE never ran" leak documented in the Redis
 *   rate-limiting guide. A MULTI/EXEC block is NOT sufficient here
 *   because we want EXPIRE to be conditional on value==1.
 *
 * Fail mode: controlled by QUOTA_FAIL_MODE.
 *   - "open"   (default): on any Redis error, allow the request and log.
 *                         Availability beats strictness for a free tier.
 *   - "closed": on error, return allowed=false with remaining=0. Only
 *                         makes sense when billing integrity matters.
 */

export interface QuotaCheck {
  allowed: boolean;
  limit: number;
  remaining: number;
  /** ISO-8601 UTC timestamp when the current window resets. */
  resetsAt: string;
  /** true if Redis was unavailable and we fell back to fail-open. */
  degraded?: boolean;
}

const INCR_WITH_EXPIRE = `
  local v = redis.call('INCR', KEYS[1])
  if v == 1 then
    redis.call('EXPIRE', KEYS[1], ARGV[1])
  end
  return v
`;

const WINDOW_SECONDS = 3600;

/** Build `quota:{deviceId}:YYYY-MM-DD-HH` in UTC. */
function bucketKey(deviceId: string, now: Date): string {
  const y = now.getUTCFullYear();
  const m = String(now.getUTCMonth() + 1).padStart(2, "0");
  const d = String(now.getUTCDate()).padStart(2, "0");
  const h = String(now.getUTCHours()).padStart(2, "0");
  return `quota:${deviceId}:${y}-${m}-${d}-${h}`;
}

/** Next UTC hour boundary — the moment this bucket resets. */
function nextResetIso(now: Date): string {
  const next = new Date(now);
  next.setUTCMinutes(0, 0, 0);
  next.setUTCHours(next.getUTCHours() + 1);
  return next.toISOString();
}

function failOpenResult(resetsAt: string): QuotaCheck {
  return {
    allowed: true,
    limit: config.QUOTA_PER_HOUR,
    remaining: config.QUOTA_PER_HOUR,
    resetsAt,
    degraded: true,
  };
}

function failClosedResult(resetsAt: string): QuotaCheck {
  return {
    allowed: false,
    limit: config.QUOTA_PER_HOUR,
    remaining: 0,
    resetsAt,
    degraded: true,
  };
}

/**
 * Atomically increment the device's hourly counter and return whether
 * the call is within quota. Safe to call on every request.
 */
export async function checkAndIncrement(deviceId: string): Promise<QuotaCheck> {
  const now = new Date();
  const key = bucketKey(deviceId, now);
  const resetsAt = nextResetIso(now);
  const limit = config.QUOTA_PER_HOUR;

  const redis = getRedis();
  if (!redis) {
    logger.warn({ deviceHash: hashDeviceId(deviceId) }, "quota: redis not configured, fail-open");
    return failOpenResult(resetsAt);
  }

  try {
    // ioredis typings return `unknown` for eval results; we know it's a number.
    const raw = (await redis.eval(
      INCR_WITH_EXPIRE,
      1,
      key,
      String(WINDOW_SECONDS),
    )) as number;
    const count = typeof raw === "number" ? raw : Number(raw);
    const remaining = Math.max(0, limit - count);
    return {
      allowed: count <= limit,
      limit,
      remaining,
      resetsAt,
    };
  } catch (err) {
    logger.warn(
      { err: err instanceof Error ? err.message : String(err), deviceHash: hashDeviceId(deviceId) },
      `quota: redis error, failing ${config.QUOTA_FAIL_MODE}`,
    );
    return config.QUOTA_FAIL_MODE === "closed"
      ? failClosedResult(resetsAt)
      : failOpenResult(resetsAt);
  }
}

/**
 * Read current quota without incrementing. Used by GET /api/v1/quota.
 * Returns a *view* — the numeric count reflects prior INCRs only.
 */
export async function readQuota(deviceId: string): Promise<QuotaCheck> {
  const now = new Date();
  const key = bucketKey(deviceId, now);
  const resetsAt = nextResetIso(now);
  const limit = config.QUOTA_PER_HOUR;

  const redis = getRedis();
  if (!redis) {
    return failOpenResult(resetsAt);
  }

  try {
    const val = await redis.get(key);
    const used = val ? Number(val) : 0;
    const remaining = Math.max(0, limit - used);
    return {
      allowed: used < limit,
      limit,
      remaining,
      resetsAt,
    };
  } catch (err) {
    logger.warn(
      { err: err instanceof Error ? err.message : String(err), deviceHash: hashDeviceId(deviceId) },
      `quota: redis read error, failing ${config.QUOTA_FAIL_MODE}`,
    );
    return config.QUOTA_FAIL_MODE === "closed"
      ? failClosedResult(resetsAt)
      : failOpenResult(resetsAt);
  }
}

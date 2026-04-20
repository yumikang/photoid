import { Redis, type RedisOptions } from "ioredis";
import { config } from "../config.js";
import { logger } from "../plugins/logger.js";

/**
 * ioredis singleton. We keep exactly one client per process.
 *
 * Design notes
 * ─────────────────────────────────────────────────────────────────
 * • lazyConnect=true — the client does not TCP-connect at import time.
 *   This matters for tests and for boot ordering (config parse must
 *   finish before we touch the network). The first command triggers
 *   connect; failures surface on the awaited call instead of on import.
 *
 * • maxRetriesPerRequest=1 — fail fast. The quota route is on the hot
 *   path of image uploads; we would rather fail-open (see QUOTA_FAIL_MODE)
 *   than stall the request while ioredis retries 20 times.
 *
 * • enableOfflineQueue=false — same reason. If we are disconnected,
 *   the command rejects immediately rather than buffering.
 *
 * • We deliberately do NOT wrap this in a custom pool or cluster layer.
 *   ioredis handles reconnect + command queueing for a single node.
 *   Cluster/Sentinel can be added later if needed without API changes
 *   for callers of getRedis().
 */

let client: Redis | null = null;
let warnedUnavailable = false;

function buildOptions(): RedisOptions {
  return {
    lazyConnect: true,
    maxRetriesPerRequest: 1,
    enableOfflineQueue: false,
    // Keep reconnect attempts bounded — exponential-ish backoff capped at 2s.
    retryStrategy: (times) => Math.min(times * 200, 2000),
    // Prevent ioredis from spamming logs on unresolved commands after close.
    connectTimeout: 3000,
  };
}

/**
 * Get (and lazily construct) the shared Redis client.
 * Returns null if REDIS_URL is falsy — callers must handle that.
 */
export function getRedis(): Redis | null {
  if (!config.REDIS_URL) return null;
  if (client) return client;

  const c = new Redis(config.REDIS_URL, buildOptions());

  c.on("error", (err: Error) => {
    // ioredis emits 'error' on every failed reconnect; avoid log flooding.
    if (!warnedUnavailable) {
      logger.warn({ err: err.message }, "redis connection error");
      warnedUnavailable = true;
    }
  });
  c.on("ready", () => {
    logger.info("redis connected");
    warnedUnavailable = false;
  });

  client = c;
  return client;
}

/**
 * Graceful shutdown. Called from the server's close hook.
 * QUIT flushes pending commands before disconnecting; DISCONNECT is a
 * hard fallback if QUIT itself times out (e.g., network partition).
 */
export async function closeRedis(): Promise<void> {
  if (!client) return;
  const c = client;
  client = null;
  try {
    // Only QUIT if the socket is actually up; otherwise quit() hangs.
    if (c.status === "ready" || c.status === "connecting") {
      await c.quit();
    } else {
      c.disconnect();
    }
  } catch (err) {
    logger.warn({ err }, "redis quit failed; forcing disconnect");
    try {
      c.disconnect();
    } catch {
      // swallow — nothing more we can do
    }
  }
}

/** Test helper: drop the cached client so the next getRedis() rebuilds. */
export function __resetRedisForTests(): void {
  if (client) {
    try {
      client.disconnect();
    } catch {
      // ignore
    }
  }
  client = null;
  warnedUnavailable = false;
}

import "dotenv/config";
import { z } from "zod";

/**
 * Environment schema. Fails fast on boot if required vars are missing
 * or malformed — preferable to runtime surprises inside a request.
 */
const EnvSchema = z.object({
  NODE_ENV: z
    .enum(["development", "test", "production"])
    .default("development"),
  PORT: z.coerce.number().int().positive().default(8080),
  HOST: z.string().default("0.0.0.0"),
  LOG_LEVEL: z
    .enum(["fatal", "error", "warn", "info", "debug", "trace", "silent"])
    .default("info"),

  GEMINI_API_KEY: z.string().min(1, "GEMINI_API_KEY is required"),
  GEMINI_MODEL: z.string().default("gemini-2.5-flash-image"),
  GEMINI_TIMEOUT_MS: z.coerce.number().int().positive().default(30_000),

  MAX_IMAGE_BYTES: z.coerce.number().int().positive().default(10 * 1024 * 1024),
  FREE_HOURLY_QUOTA: z.coerce.number().int().positive().default(20),
  // Alias used by the Redis quota store. Kept separate so the two limits
  // can diverge if product ever introduces tiers; default mirrors FREE.
  QUOTA_PER_HOUR: z.coerce.number().int().positive().default(20),

  // --- Redis (quota store) ---
  // Optional: when unset, quota routes fall back to fail-open behavior
  // (log a warning and allow requests). This keeps dev ergonomics simple
  // while still letting prod pin the URL explicitly.
  REDIS_URL: z.string().url().optional().default("redis://localhost:6379"),
  // open  = allow on Redis error (availability > exactness)
  // closed = reject on Redis error (strict billing posture)
  QUOTA_FAIL_MODE: z.enum(["open", "closed"]).default("open"),

  CORS_ORIGINS: z.string().default("*"),
});

export type AppConfig = z.infer<typeof EnvSchema> & {
  corsOrigins: string[] | true;
};

function parseCors(raw: string): string[] | true {
  const trimmed = raw.trim();
  if (trimmed === "*" || trimmed === "") return true;
  return trimmed
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
}

export function loadConfig(): AppConfig {
  const parsed = EnvSchema.safeParse(process.env);
  if (!parsed.success) {
    // Structured stderr so operators see exactly which var is wrong.
    const issues = parsed.error.issues
      .map((i) => `  - ${i.path.join(".")}: ${i.message}`)
      .join("\n");
    // eslint-disable-next-line no-console
    console.error(`[config] Invalid environment:\n${issues}`);
    process.exit(1);
  }
  return {
    ...parsed.data,
    corsOrigins: parseCors(parsed.data.CORS_ORIGINS),
  };
}

export const config = loadConfig();

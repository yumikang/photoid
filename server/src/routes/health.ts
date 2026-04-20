import type { FastifyInstance } from "fastify";
import { config } from "../config.js";

/**
 * Liveness probe. Intentionally does NOT call Gemini — that would
 * make health checks flap on upstream hiccups. Use a deeper /ready
 * probe if we later need dependency-aware checks.
 */
export async function registerHealthRoute(app: FastifyInstance): Promise<void> {
  app.get("/health", async () => ({
    status: "ok",
    service: "photoid-api",
    version: "0.1.0",
    env: config.NODE_ENV,
    model: config.GEMINI_MODEL,
    uptime_s: Math.round(process.uptime()),
  }));
}

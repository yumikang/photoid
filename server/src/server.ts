import Fastify, { type FastifyError, type FastifyInstance } from "fastify";
import helmet from "@fastify/helmet";
import cors from "@fastify/cors";
import multipart from "@fastify/multipart";
import { config } from "./config.js";
import { buildLoggerOptions, logger } from "./plugins/logger.js";
import { registerRateLimit } from "./plugins/rateLimit.js";
import { registerHealthRoute } from "./routes/health.js";
import { registerQuotaRoute } from "./routes/quota.js";
import { registerRemoveBackgroundRoute } from "./routes/removeBackground.js";
import { registerFaceDetectRoute } from "./routes/faceDetect.js";
import { closeRedis } from "./services/redis.js";
import { errorBody } from "./types.js";

export async function buildServer(): Promise<FastifyInstance> {
  const app = Fastify({
    logger: buildLoggerOptions(),
    bodyLimit: config.MAX_IMAGE_BYTES + 1024 * 1024,
    trustProxy: true, // honor X-Forwarded-* from Caddy
    disableRequestLogging: false,
    genReqId: () => crypto.randomUUID(),
  });

  // ---- Core plugins ----
  await app.register(helmet, {
    // API-only server; no CSP/inline-script concerns. Keep frame/referrer tight.
    contentSecurityPolicy: false,
    crossOriginResourcePolicy: { policy: "cross-origin" },
  });

  await app.register(cors, {
    origin: config.corsOrigins === true ? true : config.corsOrigins,
    methods: ["GET", "POST", "OPTIONS"],
    allowedHeaders: ["content-type", "x-device-id", "authorization"],
    maxAge: 86400,
  });

  await app.register(multipart, {
    limits: {
      fileSize: config.MAX_IMAGE_BYTES,
      files: 1,
      fields: 10,
    },
  });

  await registerRateLimit(app);

  // ---- Global error handler (unified response shape) ----
  app.setErrorHandler<FastifyError>((err, req, reply) => {
    req.log.error({ err }, "unhandled error");
    const status = err.statusCode && err.statusCode >= 400 ? err.statusCode : 500;
    if (status === 413) {
      return reply.code(413).send(errorBody("PAYLOAD_TOO_LARGE", err.message));
    }
    if (status === 415) {
      return reply.code(415).send(errorBody("UNSUPPORTED_MEDIA_TYPE", err.message));
    }
    if (status === 429) {
      return reply.code(429).send(errorBody("RATE_LIMITED", err.message));
    }
    if (status >= 400 && status < 500) {
      return reply.code(status).send(errorBody("BAD_REQUEST", err.message));
    }
    return reply.code(500).send(errorBody("INTERNAL_ERROR", "unexpected error"));
  });

  app.setNotFoundHandler((_req, reply) => {
    reply.code(404).send(errorBody("BAD_REQUEST", "route not found"));
  });

  // ---- Routes ----
  await registerHealthRoute(app);
  await registerQuotaRoute(app);
  await registerRemoveBackgroundRoute(app);
  await registerFaceDetectRoute(app);

  // Ensure the Redis singleton is closed when Fastify closes.
  // Registered as onClose so both graceful shutdown and test teardown
  // flush the connection.
  app.addHook("onClose", async () => {
    await closeRedis();
  });

  return app;
}

async function main(): Promise<void> {
  const app = await buildServer();

  // ---- Graceful shutdown ----
  const close = async (signal: string): Promise<void> => {
    logger.info({ signal }, "shutdown signal received");
    try {
      await app.close();
      logger.info("server closed cleanly");
      process.exit(0);
    } catch (err) {
      logger.error({ err }, "error during shutdown");
      process.exit(1);
    }
  };
  process.on("SIGTERM", () => void close("SIGTERM"));
  process.on("SIGINT", () => void close("SIGINT"));
  process.on("unhandledRejection", (reason) => {
    logger.error({ reason }, "unhandledRejection");
  });
  process.on("uncaughtException", (err) => {
    logger.fatal({ err }, "uncaughtException");
    // let the orchestrator restart us
    process.exit(1);
  });

  try {
    await app.listen({ port: config.PORT, host: config.HOST });
  } catch (err) {
    logger.fatal({ err }, "failed to start server");
    process.exit(1);
  }
}

// Run when invoked directly (not when imported by tests).
const isMain = import.meta.url === `file://${process.argv[1]}`;
if (isMain) {
  void main();
}

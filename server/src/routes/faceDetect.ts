import type { FastifyInstance } from "fastify";
import { errorBody } from "../types.js";

/**
 * STUB for PRD §7.2 face-detect. Real implementation planned for v2
 * (server-side ML Kit / Gemini vision call for spec validation:
 * face-height ratio, eye position, tilt — see PRD §3.2).
 *
 * Returning 501 keeps the contract explicit and observable so
 * clients can feature-flag cleanly.
 */
export async function registerFaceDetectRoute(
  app: FastifyInstance,
): Promise<void> {
  app.post("/api/v1/face-detect", async (_req, reply) => {
    return reply
      .code(501)
      .send(
        errorBody(
          "NOT_IMPLEMENTED",
          "face-detect is planned for v2; client-side google_mlkit_face_detection is canonical for v1",
        ),
      );
  });
}

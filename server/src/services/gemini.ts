import { GoogleGenAI } from "@google/genai";
import { config } from "../config.js";
import { logger } from "../plugins/logger.js";

/**
 * Gemini 2.5 Flash Image ("Nano Banana") client wrapper.
 *
 * Retouch-portrait prompt strategy (see NANO_BANANA_REPORT.md §6):
 *   The model is conversational — we pass the source image via `inlineData`
 *   and a compact, imperative edit instruction that encodes an IDENTITY LOCK
 *   plus an allow/forbid list. The goal is a solid-background ID photo
 *   style retouch without biometric drift.
 *
 *   The per-call `bg_color`, `preset`, and `retouch_level` parameters are
 *   woven into the prompt so the SAME model can produce different looks
 *   without recompiling. Values are validated/normalized by the route.
 *
 * Timeout: The @google/genai SDK's `httpOptions.timeout` is currently
 *   unreliable on `models.generateContent` (upstream bug), so we enforce
 *   our own ceiling with Promise.race + setTimeout. The timer is always
 *   cleared in finally, including on the happy path.
 *
 * Response shape: response.candidates[0].content.parts[] — each part is
 *   either text or inlineData ({ mimeType, data: base64 }). We pick the
 *   first image part; if none exists we surface GeminiNoImageError so the
 *   route maps it to 502.
 */

export type RetouchLevel = "light" | "medium" | "korean";

export interface RetouchOptions {
  /** Solid background color in "#RRGGBB"; when omitted the prompt asks for transparent PNG. */
  bgColor?: string;
  /**
   * Optional preset hint passed through to the prompt. Either a legacy size
   * tier (`id_sm` / `id_md` / `id_lg`) or a country+document key such as
   * `kr_passport`, `jp_visa`, `jp_businesscard`. See
   * {@link PRESET_FRAMING_HINTS} for product-specific framing guidance.
   */
  preset?: string;
  /** Retouch intensity; defaults to "light" (more conservative, less drift). */
  retouchLevel?: RetouchLevel;
}

/**
 * Per-preset framing guidance woven into the prompt. Using the product-level
 * key (vs. an abstract size tier) lets the prompt encode intent — e.g. a
 * passport headshot is framed very differently from a business-card portrait
 * even when the output canvas size is similar.
 *
 * Keep this in sync with the whitelist in `removeBackground.ts` and the
 * Dart-side `kSupportedPresets`. Unknown presets fall through to the generic
 * ID headshot directive below.
 */
const PRESET_FRAMING_HINTS: Record<string, string> = {
  // Korea.
  kr_passport:
    "Korean passport headshot: head occupies 70-80% of frame height, straight-on view, full face centered, crown to chin clearly visible, shoulders cropped just below the clavicles.",
  kr_id:
    "Korean resident ID headshot: tight face crop, top of head near the upper edge, chin roughly 1/6 up from the bottom, neutral expression.",
  kr_half:
    "Korean half-ID (반명함) framing: upper-body portrait with both shoulders visible, head centered in the upper third.",
  kr_businesscard:
    "Korean business-card portrait: upper-body framing including both shoulders and neckline; more breathing room around the head than a passport shot.",
  // Japan.
  jp_passport:
    "Japanese passport headshot: head height 32-36mm of a 45mm frame, centered, chin to crown clearly within frame, relaxed shoulders.",
  jp_visa:
    "Japanese visa style square framing: face centered, head roughly 70% of frame height, symmetric margins, no tilt.",
  jp_mynumber:
    "Japanese MyNumber card headshot: close ID-style crop, head occupies ~80% of frame height, plain expression.",
  jp_resume:
    "Japanese resume photo (履歴書): upper-body portrait including shoulders, head in upper third, slightly more context than a passport shot.",
  jp_businesscard:
    "Japanese business-card portrait: upper-body framing with full shoulders and neckline visible.",
};

/**
 * Derive the framing sentence for a given preset. Product-specific keys get
 * tailored guidance; legacy size tiers and unknown values fall back to the
 * generic ID/passport directive so the prompt stays well-formed.
 */
function framingHintForPreset(preset?: string): string {
  if (!preset) {
    return "Target framing: ID/passport style headshot, single centered subject.";
  }
  const hint = PRESET_FRAMING_HINTS[preset];
  if (hint) {
    return `Preset: ${preset} (ID photo cut sheet). ${hint}`;
  }
  return `Preset: ${preset} (ID photo cut sheet). Keep framing consistent with an ID/passport style headshot.`;
}

/**
 * Build the Gemini prompt from per-call options. The IDENTITY LOCK and
 * FORBIDDEN blocks are always present; the background directive changes
 * based on whether bg_color was supplied.
 */
export function buildRetouchPrompt(opts: RetouchOptions = {}): string {
  const level: RetouchLevel = opts.retouchLevel ?? "light";
  const bgDirective = opts.bgColor
    ? `Replace the background with a SOLID, EVENLY LIT ${opts.bgColor} color (no gradients, no shadows, no texture).`
    : "Remove the background completely and output a transparent PNG with only the subject visible.";
  const levelDirective = (() => {
    switch (level) {
      case "korean":
        // Korean studio ID photo convention — noticeably retouched look, but
        // identity preserved. Mirrors what "증명사진 스튜디오" outputs: tone
        // evening, dark-circle softening, blemish removal, hair tidying, a
        // gentle overall brightness lift, and eye-whites cleanup. We do NOT
        // reshape anything — IDENTITY LOCK below still applies.
        return [
          "Apply a Korean-studio ID photo retouch look (뽀샵 보정) with restraint:",
          "- Even out skin tone and reduce redness; keep pores and texture visible.",
          "- Clean up temporary blemishes, acne, and mild dark circles (but keep moles/freckles/permanent marks).",
          "- Lightly brighten eye whites without changing eye shape or color.",
          "- Tidy flyaway hairs and define the hair silhouette.",
          "- Gentle overall brightness/clarity lift (roughly +3~5%, no HDR look).",
          "- Absolutely no face reshaping, no jaw slimming, no eye enlargement, no makeup addition.",
        ].join("\n");
      case "medium":
        return "Apply subtle skin tone evening and mild blemish reduction only for temporary marks (no permanent features).";
      case "light":
      default:
        return "Apply minimal smoothing of temporary blemishes only; keep natural skin texture.";
    }
  })();
  const presetHint = framingHintForPreset(opts.preset);

  // Order matters: task first, IDENTITY LOCK second, ALLOWED, FORBIDDEN,
  // OUTPUT. This mirrors the gating structure in NANO_BANANA_REPORT §6.
  return [
    "Task: Studio-quality ID photo retouch of the person in the input image.",
    presetHint,
    "",
    "IDENTITY LOCK (CRITICAL):",
    "- Preserve facial features EXACTLY: eyes, nose, mouth, jaw, ears, skin texture.",
    "- Do NOT modify face shape, eye color/size, or facial proportions.",
    "- Keep all moles, freckles, scars, and permanent marks.",
    "- The output must be biometrically similar to the source; the same person must be recognizable.",
    "",
    "POSE CORRECTION (required for ID photos):",
    "- If the head is tilted, turned, or looking to the side, rotate/redirect the head so the face is DIRECTLY FRONTAL — facing the camera straight-on.",
    "- Eyes must look STRAIGHT AT THE CAMERA. Correct any sideways or downward gaze.",
    "- Head must be LEVEL (no tilt). Correct any roll.",
    "- Shoulders should face forward, roughly square to the camera.",
    "- This pose correction is ALLOWED and REQUIRED even though other identity features are locked below.",
    "",
    "EDITS ALLOWED:",
    `- ${bgDirective}`,
    "- Tidy the hair-background boundary with clean edges; remove small flyaway hairs only.",
    "- Even, soft studio lighting; reduce harsh facial shadows without changing geometry.",
    `- ${levelDirective}`,
    "",
    "EDITS FORBIDDEN:",
    "- Do NOT apply makeup, whiten teeth, enlarge or reshape eyes, slim the jaw.",
    "- Do NOT apply any beauty filter or plastic skin smoothing.",
    "- Do NOT change clothing color or hairstyle.",
    "- Do NOT add or remove accessories (glasses, earrings, etc.).",
    "- Do NOT add watermarks, logos, borders, or generative artifacts.",
    "- Do NOT change the person's identity — the same person must remain clearly recognizable.",
    "",
    "OUTPUT:",
    "- Single centered subject, neutral expression (slight natural smile OK), mouth closed or barely parted.",
    "- Face FULLY FRONTAL, both eyes open and looking directly at the camera, head level.",
    "- Portrait orientation, full head and upper shoulders visible, NOT cropped at the crown.",
    "- High-resolution PNG.",
  ].join("\n");
}

export interface RemoveBackgroundResult {
  imageBase64: string; // PNG bytes, base64
  mimeType: string; // typically "image/png"
  latencyMs: number;
}

let client: GoogleGenAI | null = null;
function getClient(): GoogleGenAI {
  if (!client) {
    client = new GoogleGenAI({ apiKey: config.GEMINI_API_KEY });
  }
  return client;
}

export class GeminiTimeoutError extends Error {
  constructor(ms: number) {
    super(`Gemini request exceeded ${ms}ms`);
    this.name = "GeminiTimeoutError";
  }
}

export class GeminiNoImageError extends Error {
  constructor() {
    super("Gemini response contained no image part");
    this.name = "GeminiNoImageError";
  }
}

export class GeminiUpstreamError extends Error {
  constructor(cause: unknown) {
    super(
      `Gemini upstream error: ${cause instanceof Error ? cause.message : String(cause)}`,
    );
    this.name = "GeminiUpstreamError";
  }
}

/**
 * Call Gemini to retouch the portrait. The image stays in memory only —
 * no disk/DB writes (see PRD §13).
 */
export async function removeBackground(
  imageBase64: string,
  mimeType: string,
  reqId?: string,
  options: RetouchOptions = {},
): Promise<RemoveBackgroundResult> {
  const ai = getClient();
  const started = Date.now();
  const prompt = buildRetouchPrompt(options);
  let timer: NodeJS.Timeout | undefined;
  const timeoutPromise = new Promise<never>((_, reject) => {
    timer = setTimeout(() => {
      reject(new GeminiTimeoutError(config.GEMINI_TIMEOUT_MS));
    }, config.GEMINI_TIMEOUT_MS);
  });

  try {
    const response = await Promise.race([
      ai.models.generateContent({
        model: config.GEMINI_MODEL,
        contents: [
          { text: prompt },
          { inlineData: { mimeType, data: imageBase64 } },
        ],
      }),
      timeoutPromise,
    ]);

    const parts = response.candidates?.[0]?.content?.parts ?? [];
    for (const part of parts) {
      const inline = part.inlineData;
      if (inline?.data) {
        return {
          imageBase64: inline.data,
          mimeType: inline.mimeType ?? "image/png",
          latencyMs: Date.now() - started,
        };
      }
    }
    throw new GeminiNoImageError();
  } catch (err) {
    if (err instanceof GeminiTimeoutError) throw err;
    if (err instanceof GeminiNoImageError) throw err;
    logger.warn({ reqId, err }, "gemini upstream failure");
    throw new GeminiUpstreamError(err);
  } finally {
    if (timer) clearTimeout(timer);
  }
}

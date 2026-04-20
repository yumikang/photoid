/**
 * Shared types. Kept small on purpose — the rule here is
 * "simple proxy, no extra abstraction".
 */

export interface ErrorBody {
  error: {
    code: string;
    message: string;
  };
}

export type PortraitOperation = "remove_background";

export interface RemoveBackgroundJsonRequest {
  device_id: string;
  image: string; // base64 (no data: prefix)
  format?: "png" | "jpeg";
}

export interface RemoveBackgroundSuccessData {
  operation: PortraitOperation;
  image_base64: string;
  mime_type: string;
}

export interface RemoveBackgroundSuccessMeta {
  request_id: string;
  processing_time_ms: number;
}

export interface RemoveBackgroundResponse {
  success: true;
  data: RemoveBackgroundSuccessData;
  error: null;
  meta: RemoveBackgroundSuccessMeta;
  // Deprecated aliases kept for existing clients during migration.
  image: string; // base64 PNG
  processing_time_ms: number;
}

export interface QuotaResponse {
  device_id: string;
  limit: number;
  remaining: number;
  resets_at: string; // ISO-8601
}

export type ErrorCode =
  | "BAD_REQUEST"
  | "PAYLOAD_TOO_LARGE"
  | "UNSUPPORTED_MEDIA_TYPE"
  | "MISSING_DEVICE_ID"
  | "RATE_LIMITED"
  | "QUOTA_EXCEEDED"
  | "UPSTREAM_TIMEOUT"
  | "UPSTREAM_ERROR"
  | "NO_IMAGE_IN_RESPONSE"
  | "INTERNAL_ERROR"
  | "NOT_IMPLEMENTED";

export function errorBody(code: ErrorCode, message: string): ErrorBody {
  return { error: { code, message } };
}

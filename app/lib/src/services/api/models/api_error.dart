import 'package:dio/dio.dart';

/// 백엔드 에러 코드 (API.md §1.3).
enum ApiErrorCode {
  invalidImage,
  faceNotFound,
  multipleFaces,
  quotaExceeded,
  badRequest,
  missingDeviceId,
  unsupportedMediaType,
  upstreamError,
  noImageInResponse,
  timeout,
  unauthorized,
  payloadTooLarge,
  rateLimited,
  network,
  unknown,
}

ApiErrorCode _codeFromString(String? s) {
  switch (s) {
    case 'BAD_REQUEST':
      return ApiErrorCode.badRequest;
    case 'INVALID_IMAGE':
      return ApiErrorCode.invalidImage;
    case 'FACE_NOT_FOUND':
      return ApiErrorCode.faceNotFound;
    case 'MULTIPLE_FACES':
      return ApiErrorCode.multipleFaces;
    case 'MISSING_DEVICE_ID':
      return ApiErrorCode.missingDeviceId;
    case 'UNSUPPORTED_MEDIA_TYPE':
      return ApiErrorCode.unsupportedMediaType;
    case 'QUOTA_EXCEEDED':
      return ApiErrorCode.quotaExceeded;
    case 'RATE_LIMITED':
      return ApiErrorCode.rateLimited;
    case 'UPSTREAM_ERROR':
      return ApiErrorCode.upstreamError;
    case 'NO_IMAGE_IN_RESPONSE':
      return ApiErrorCode.noImageInResponse;
    case 'UPSTREAM_TIMEOUT':
    case 'TIMEOUT':
      return ApiErrorCode.timeout;
    case 'UNAUTHORIZED':
      return ApiErrorCode.unauthorized;
    case 'PAYLOAD_TOO_LARGE':
      return ApiErrorCode.payloadTooLarge;
    default:
      return ApiErrorCode.unknown;
  }
}

/// 앱 전역에서 사용하는 API 에러 타입. sealed 흉내 (Dart 3 sealed).
class ApiError implements Exception {
  final ApiErrorCode code;
  final String message;
  final int? httpStatus;
  final String? requestId;

  const ApiError({
    required this.code,
    required this.message,
    this.httpStatus,
    this.requestId,
  });

  factory ApiError.fromDioException(DioException e) {
    // Timeout
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return const ApiError(
        code: ApiErrorCode.timeout,
        message: '처리 시간이 초과되었습니다.',
      );
    }

    // Network (no response)
    final response = e.response;
    if (response == null) {
      return const ApiError(
        code: ApiErrorCode.network,
        message: '네트워크에 연결할 수 없습니다.',
      );
    }

    // Try JSON body with standard error envelope
    final data = response.data;
    if (data is Map) {
      final err = data['error'];
      final meta = data['meta'];
      if (err is Map) {
        return ApiError(
          code: _codeFromString(err['code'] as String?),
          message:
              (err['message'] as String?) ??
              'Unknown error (${response.statusCode})',
          httpStatus: response.statusCode,
          requestId: meta is Map ? meta['request_id'] as String? : null,
        );
      }
    }

    // Fallback by HTTP status
    final status = response.statusCode ?? 0;
    final code = switch (status) {
      400 => ApiErrorCode.badRequest,
      401 => ApiErrorCode.unauthorized,
      413 => ApiErrorCode.payloadTooLarge,
      422 => ApiErrorCode.faceNotFound,
      429 => ApiErrorCode.quotaExceeded,
      502 => ApiErrorCode.upstreamError,
      504 => ApiErrorCode.timeout,
      _ => ApiErrorCode.unknown,
    };
    return ApiError(code: code, message: 'HTTP $status', httpStatus: status);
  }

  @override
  String toString() => 'ApiError($code, $message, http=$httpStatus)';
}

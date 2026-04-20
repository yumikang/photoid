import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'interceptors/device_id_interceptor.dart';
import 'interceptors/error_interceptor.dart';
import 'models/api_error.dart';
import 'models/remove_background_request.dart';
import 'models/remove_background_response.dart';

/// 베이스 URL. `--dart-define=PHOTOID_API_BASE=https://api-stg.photoid.codeb.kr` 로 교체.
const _baseUrl = String.fromEnvironment(
  'PHOTOID_API_BASE',
  defaultValue: 'https://api.photoid.local',
);

class PhotoIdApiClient {
  final Dio _dio;

  PhotoIdApiClient._(this._dio);

  factory PhotoIdApiClient.create() {
    final dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 30),
        headers: {'Accept': 'image/png'},
      ),
    );
    dio.interceptors
      ..add(DeviceIdInterceptor())
      ..add(ErrorInterceptor());
    return PhotoIdApiClient._(dio);
  }

  /// 인물 보정 API 호출.
  ///
  /// 백엔드 엔드포인트는 현재 `POST /api/v1/remove-background`를 유지한다.
  Future<PortraitRetouchResponse> retouchPortrait(
    PortraitRetouchRequest req,
  ) async {
    final formMap = <String, dynamic>{
      'image': await MultipartFile.fromFile(
        req.imageFile.path,
        filename: _inferFilename(req.imageFile.path),
      ),
      if (req.backgroundColor != null) 'bg_color': req.backgroundColor,
      if (req.preset != null) 'preset': req.preset,
      // 서버 v7에서 `light | medium | korean` 3단계 지원. 미전송 시 서버 기본값(light).
      if (req.retouchLevel != null) 'retouch_level': req.retouchLevel,
    };

    try {
      final response = await _dio.post<List<int>>(
        '/api/v1/remove-background',
        data: FormData.fromMap(formMap),
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Accept': 'image/png'},
        ),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const ApiError(
          code: ApiErrorCode.unknown,
          message: 'Empty response body',
        );
      }
      return PortraitRetouchResponse(
        pngBytes: Uint8List.fromList(bytes),
        processingTimeMs: int.tryParse(
          response.headers.value('x-processing-time-ms') ?? '',
        ),
        rateLimitRemaining: int.tryParse(
          response.headers.value('x-ratelimit-remaining') ?? '',
        ),
      );
    } on DioException catch (e) {
      final err = e.error;
      if (err is ApiError) throw err;
      throw ApiError.fromDioException(e);
    }
  }

  @Deprecated('Use retouchPortrait instead.')
  Future<RemoveBackgroundResponse> removeBackground(
    RemoveBackgroundRequest req,
  ) async {
    final response = await retouchPortrait(req);
    return RemoveBackgroundResponse.fromPortraitRetouch(response);
  }

  String _inferFilename(String path) {
    final slash = path.lastIndexOf(Platform.pathSeparator);
    return slash >= 0 ? path.substring(slash + 1) : path;
  }
}

final photoIdApiClientProvider = Provider<PhotoIdApiClient>((ref) {
  return PhotoIdApiClient.create();
});

import 'package:dio/dio.dart';

import '../models/api_error.dart';

/// DioException을 `ApiError`로 표준화하여 재던진다.
class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final apiError = ApiError.fromDioException(err);
    handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        error: apiError,
        type: err.type,
        response: err.response,
        stackTrace: err.stackTrace,
      ),
    );
  }
}

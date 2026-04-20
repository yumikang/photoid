/// 모든 소셜 로그인 실패를 단일 sealed 계층으로 표현한다.
///
/// 상위 Controller/UI 는 `switch` 로 패턴 매칭하여 분기 처리한다.
sealed class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '${runtimeType.toString()}($message)';
}

/// 사용자가 의도적으로 로그인 시트/다이얼로그를 취소한 경우.
class AuthCancelled extends AuthFailure {
  const AuthCancelled({Object? cause})
    : super('사용자가 로그인을 취소했습니다.', cause: cause);
}

/// 네트워크 오류 (타임아웃/오프라인).
class AuthNetworkFailure extends AuthFailure {
  const AuthNetworkFailure({Object? cause})
    : super('네트워크 연결을 확인해주세요.', cause: cause);
}

/// 각 SDK 내부에서 발생한 프로바이더별 오류.
class AuthProviderFailure extends AuthFailure {
  const AuthProviderFailure(super.message, {super.cause});
}

/// 플랫폼 미지원 (예: Android 에서 Apple 로그인 시도).
class AuthUnsupportedPlatform extends AuthFailure {
  const AuthUnsupportedPlatform(super.message);
}

/// 기타 예측 불가 오류.
class AuthUnknownFailure extends AuthFailure {
  const AuthUnknownFailure({Object? cause})
    : super('알 수 없는 오류가 발생했습니다.', cause: cause);
}

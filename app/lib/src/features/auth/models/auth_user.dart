/// 로그인 공급자 식별자.
enum AuthProvider { kakao, line, apple, google }

extension AuthProviderX on AuthProvider {
  String get id {
    switch (this) {
      case AuthProvider.kakao:
        return 'kakao';
      case AuthProvider.line:
        return 'line';
      case AuthProvider.apple:
        return 'apple';
      case AuthProvider.google:
        return 'google';
    }
  }
}

/// 각 SDK 응답을 정규화한 공통 사용자 모델.
///
/// `provider` + `providerUserId` 조합이 1차 키이며,
/// 서버 account-linking(이메일 해시 기반)은 상위 레이어에서 수행한다.
class AuthUser {
  const AuthUser({
    required this.provider,
    required this.providerUserId,
    this.email,
    this.displayName,
    this.profileImageUrl,
  });

  final AuthProvider provider;
  final String providerUserId;
  final String? email;
  final String? displayName;
  final String? profileImageUrl;

  AuthUser copyWith({
    AuthProvider? provider,
    String? providerUserId,
    String? email,
    String? displayName,
    String? profileImageUrl,
  }) {
    return AuthUser(
      provider: provider ?? this.provider,
      providerUserId: providerUserId ?? this.providerUserId,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
    );
  }

  @override
  String toString() =>
      'AuthUser(${provider.id}:$providerUserId, email=$email, name=$displayName)';
}

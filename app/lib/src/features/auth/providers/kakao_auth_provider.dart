import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

import '../../../core/auth/token_storage.dart';
import '../models/auth_failure.dart';
import '../models/auth_user.dart';

/// 카카오 로그인.
///
/// SDK 초기화(`KakaoSdk.init`)는 앱 부트스트랩(main.dart)에서 수행해야 한다.
/// 토큰은 SDK 기본 SharedPreferences 대신 `TokenStorage` 에 별도 저장한다.
class KakaoAuthProvider {
  KakaoAuthProvider(this._tokenStorage);

  final TokenStorage _tokenStorage;

  Future<AuthUser> signIn() async {
    try {
      final OAuthToken token = await isKakaoTalkInstalled()
          ? await _loginWithTalkFallbackToAccount()
          : await UserApi.instance.loginWithKakaoAccount();

      await _tokenStorage.saveAccessToken(
        AuthProvider.kakao.id,
        token.accessToken,
      );
      if (token.refreshToken != null) {
        await _tokenStorage.saveRefreshToken(
          AuthProvider.kakao.id,
          token.refreshToken!,
        );
      }
      if (token.idToken != null) {
        await _tokenStorage.saveIdToken(
          AuthProvider.kakao.id,
          token.idToken!,
        );
      }

      final User user = await UserApi.instance.me();
      return AuthUser(
        provider: AuthProvider.kakao,
        providerUserId: user.id.toString(),
        email: user.kakaoAccount?.email,
        displayName: user.kakaoAccount?.profile?.nickname,
        profileImageUrl: user.kakaoAccount?.profile?.profileImageUrl,
      );
    } on KakaoAuthException catch (e) {
      if (e.error == AuthErrorCause.accessDenied) {
        throw AuthCancelled(cause: e);
      }
      throw AuthProviderFailure('카카오 로그인 실패: ${e.error}', cause: e);
    } on KakaoClientException catch (e) {
      if (e.reason == ClientErrorCause.cancelled) {
        throw AuthCancelled(cause: e);
      }
      throw AuthProviderFailure('카카오 클라이언트 오류: ${e.reason}', cause: e);
    } catch (e) {
      throw AuthUnknownFailure(cause: e);
    }
  }

  /// KakaoTalk 앱이 취소/실패 시 웹 계정 로그인으로 자동 폴백.
  Future<OAuthToken> _loginWithTalkFallbackToAccount() async {
    try {
      return await UserApi.instance.loginWithKakaoTalk();
    } catch (_) {
      return UserApi.instance.loginWithKakaoAccount();
    }
  }

  /// 단순 로그아웃 (토큰 폐기, 서비스 가입은 유지).
  Future<void> signOut() async {
    try {
      await UserApi.instance.logout();
    } finally {
      await _tokenStorage.clearProvider(AuthProvider.kakao.id);
    }
  }

  /// 서비스 탈퇴: 서버와의 연결도 끊는다 (ADR-003 탈퇴 처리).
  Future<void> unlink() async {
    try {
      await UserApi.instance.unlink();
    } finally {
      await _tokenStorage.clearProvider(AuthProvider.kakao.id);
    }
  }
}

final kakaoAuthProvider = Provider<KakaoAuthProvider>((ref) {
  return KakaoAuthProvider(ref.watch(tokenStorageProvider));
});

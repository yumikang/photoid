import 'package:flutter/services.dart';
import 'package:flutter_line_sdk/flutter_line_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/token_storage.dart';
import '../models/auth_failure.dart';
import '../models/auth_user.dart';

/// LINE 로그인 (일본 시장 기본 공급자).
///
/// `LineSDK.instance.setup(channelId)` 는 앱 부트스트랩에서 1회 호출.
/// 플레이스홀더 CHANNEL_ID 는 배포 전 반드시 교체.
class LineAuthProvider {
  LineAuthProvider(this._tokenStorage);

  static const List<String> _scopes = <String>['profile', 'openid', 'email'];

  final TokenStorage _tokenStorage;

  Future<AuthUser> signIn() async {
    try {
      final LoginResult result = await LineSDK.instance.login(scopes: _scopes);

      final accessToken = result.accessToken.value;
      await _tokenStorage.saveAccessToken(AuthProvider.line.id, accessToken);
      final idTokenRaw = result.accessToken.idTokenRaw;
      if (idTokenRaw != null) {
        await _tokenStorage.saveIdToken(AuthProvider.line.id, idTokenRaw);
      }

      return AuthUser(
        provider: AuthProvider.line,
        providerUserId: result.userProfile?.userId ?? '',
        email: result.accessToken.email,
        displayName: result.userProfile?.displayName,
        profileImageUrl: result.userProfile?.pictureUrl,
      );
    } on PlatformException catch (e) {
      if (e.code == 'CANCEL' || e.code == 'USER_CANCELLED') {
        throw AuthCancelled(cause: e);
      }
      if (e.code == 'NETWORK_ERROR') {
        throw AuthNetworkFailure(cause: e);
      }
      throw AuthProviderFailure('LINE 로그인 실패: ${e.code}', cause: e);
    } catch (e) {
      throw AuthUnknownFailure(cause: e);
    }
  }

  Future<void> signOut() async {
    try {
      await LineSDK.instance.logout();
    } finally {
      await _tokenStorage.clearProvider(AuthProvider.line.id);
    }
  }

  /// LINE 은 명시적 unlink API 가 없어 로그아웃 + 서버 revoke 로 처리한다.
  Future<void> unlink() => signOut();
}

final lineAuthProvider = Provider<LineAuthProvider>((ref) {
  return LineAuthProvider(ref.watch(tokenStorageProvider));
});

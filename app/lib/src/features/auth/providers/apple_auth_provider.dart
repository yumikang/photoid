import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../core/auth/token_storage.dart';
import '../models/auth_failure.dart';
import '../models/auth_user.dart';

/// Apple 로그인 (iOS App Store 가이드라인 4.8 대응, iOS 전용).
///
/// Android 에서 호출 시 `AuthUnsupportedPlatform` 으로 실패시킨다.
class AppleAuthProvider {
  AppleAuthProvider(this._tokenStorage);

  final TokenStorage _tokenStorage;

  /// 현재 기기/플랫폼에서 Apple 로그인 사용 가능 여부.
  bool get isAvailable {
    if (kIsWeb) return false;
    return Platform.isIOS || Platform.isMacOS;
  }

  Future<AuthUser> signIn() async {
    if (!isAvailable) {
      throw const AuthUnsupportedPlatform('Apple 로그인은 iOS 에서만 지원됩니다.');
    }

    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: <AppleIDAuthorizationScopes>[
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      if (credential.identityToken != null) {
        await _tokenStorage.saveIdToken(
          AuthProvider.apple.id,
          credential.identityToken!,
        );
      }
      if (credential.authorizationCode.isNotEmpty) {
        await _tokenStorage.saveAccessToken(
          AuthProvider.apple.id,
          credential.authorizationCode,
        );
      }

      final name = <String?>[
        credential.givenName,
        credential.familyName,
      ].whereType<String>().where((e) => e.isNotEmpty).join(' ');

      return AuthUser(
        provider: AuthProvider.apple,
        providerUserId: credential.userIdentifier ?? '',
        email: credential.email,
        displayName: name.isEmpty ? null : name,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        throw AuthCancelled(cause: e);
      }
      throw AuthProviderFailure('Apple 로그인 실패: ${e.code}', cause: e);
    } on SignInWithAppleNotSupportedException catch (e) {
      throw AuthUnsupportedPlatform(e.message);
    } catch (e) {
      throw AuthUnknownFailure(cause: e);
    }
  }

  /// Apple 은 클라이언트 단독 로그아웃 API 가 없고 서버 revoke 필수.
  /// 로컬 토큰만 제거하고 실제 revoke 는 상위 Controller 가 서버 호출로 처리.
  Future<void> signOut() =>
      _tokenStorage.clearProvider(AuthProvider.apple.id);

  Future<void> unlink() => signOut();
}

final appleAuthProvider = Provider<AppleAuthProvider>((ref) {
  return AppleAuthProvider(ref.watch(tokenStorageProvider));
});

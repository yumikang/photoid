import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/auth/token_storage.dart';
import '../models/auth_failure.dart';
import '../models/auth_user.dart';

/// Google 로그인 (한·일·전세계 공통 지원 공급자).
class GoogleAuthProvider {
  GoogleAuthProvider(this._tokenStorage, {GoogleSignIn? googleSignIn})
    : _googleSignIn =
          googleSignIn ??
          GoogleSignIn(scopes: const <String>['email', 'profile']);

  final TokenStorage _tokenStorage;
  final GoogleSignIn _googleSignIn;

  Future<AuthUser> signIn() async {
    try {
      final GoogleSignInAccount? account = await _googleSignIn.signIn();
      if (account == null) {
        throw const AuthCancelled();
      }

      final auth = await account.authentication;
      if (auth.accessToken != null) {
        await _tokenStorage.saveAccessToken(
          AuthProvider.google.id,
          auth.accessToken!,
        );
      }
      if (auth.idToken != null) {
        await _tokenStorage.saveIdToken(
          AuthProvider.google.id,
          auth.idToken!,
        );
      }

      return AuthUser(
        provider: AuthProvider.google,
        providerUserId: account.id,
        email: account.email,
        displayName: account.displayName,
        profileImageUrl: account.photoUrl,
      );
    } on AuthFailure {
      rethrow;
    } catch (e) {
      throw AuthProviderFailure('Google 로그인 실패', cause: e);
    }
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } finally {
      await _tokenStorage.clearProvider(AuthProvider.google.id);
    }
  }

  /// 탈퇴 시 서비스 연결도 해제 (ADR-003).
  Future<void> unlink() async {
    try {
      await _googleSignIn.disconnect();
    } finally {
      await _tokenStorage.clearProvider(AuthProvider.google.id);
    }
  }
}

final googleAuthProvider = Provider<GoogleAuthProvider>((ref) {
  return GoogleAuthProvider(ref.watch(tokenStorageProvider));
});

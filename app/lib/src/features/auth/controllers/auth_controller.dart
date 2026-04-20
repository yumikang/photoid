import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/auth_failure.dart';
import '../models/auth_user.dart';
import '../providers/apple_auth_provider.dart';
import '../providers/google_auth_provider.dart';
import '../providers/kakao_auth_provider.dart';
import '../providers/line_auth_provider.dart';

/// 인증 상태 4단계.
sealed class AuthState {
  const AuthState();
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthLoading extends AuthState {
  const AuthLoading(this.provider);
  final AuthProvider provider;
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);
  final AuthUser user;
}

class AuthError extends AuthState {
  const AuthError(this.failure);
  final AuthFailure failure;
}

/// 4개 SDK 를 단일 진입점으로 통합하는 Notifier.
///
/// UI 는 `signInWith(provider)` 한 번만 호출하면 내부에서 올바른 SDK 로 디스패치된다.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthUnauthenticated();

  Future<void> signInWith(AuthProvider provider) async {
    state = AuthLoading(provider);
    try {
      final user = switch (provider) {
        AuthProvider.kakao => await ref.read(kakaoAuthProvider).signIn(),
        AuthProvider.line => await ref.read(lineAuthProvider).signIn(),
        AuthProvider.apple => await ref.read(appleAuthProvider).signIn(),
        AuthProvider.google => await ref.read(googleAuthProvider).signIn(),
      };
      state = AuthAuthenticated(user);
    } on AuthFailure catch (e) {
      state = AuthError(e);
    } catch (e) {
      state = AuthError(AuthUnknownFailure(cause: e));
    }
  }

  /// 로그아웃 (토큰/세션만 파기, 서비스 가입 유지).
  Future<void> signOut() async {
    final current = state;
    if (current is! AuthAuthenticated) return;

    try {
      switch (current.user.provider) {
        case AuthProvider.kakao:
          await ref.read(kakaoAuthProvider).signOut();
          break;
        case AuthProvider.line:
          await ref.read(lineAuthProvider).signOut();
          break;
        case AuthProvider.apple:
          await ref.read(appleAuthProvider).signOut();
          break;
        case AuthProvider.google:
          await ref.read(googleAuthProvider).signOut();
          break;
      }
    } finally {
      state = const AuthUnauthenticated();
    }
  }

  /// 계정 탈퇴: 각 SDK 의 unlink/disconnect 호출 (ADR-003).
  Future<void> unlink() async {
    final current = state;
    if (current is! AuthAuthenticated) return;

    try {
      switch (current.user.provider) {
        case AuthProvider.kakao:
          await ref.read(kakaoAuthProvider).unlink();
          break;
        case AuthProvider.line:
          await ref.read(lineAuthProvider).unlink();
          break;
        case AuthProvider.apple:
          await ref.read(appleAuthProvider).unlink();
          break;
        case AuthProvider.google:
          await ref.read(googleAuthProvider).unlink();
          break;
      }
    } finally {
      state = const AuthUnauthenticated();
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

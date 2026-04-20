import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/auth_user.dart';

/// 로케일/플랫폼별로 노출할 공급자 목록을 계산한다 (ADR-003).
///
/// 순서 규칙:
/// - ko: [kakao, apple(iOS만), google]
/// - ja: [line, apple(iOS만), google]
/// - 그 외: [apple(iOS만), google]
class AuthService {
  const AuthService();

  bool get _isApplePlatform {
    if (kIsWeb) return false;
    return Platform.isIOS || Platform.isMacOS;
  }

  List<AuthProvider> availableProviders(String languageCode) {
    final providers = <AuthProvider>[];

    switch (languageCode) {
      case 'ko':
        providers.add(AuthProvider.kakao);
        break;
      case 'ja':
        providers.add(AuthProvider.line);
        break;
    }

    // iOS 는 App Store 4.8 가이드라인에 따라 Apple 로그인 필수.
    if (_isApplePlatform) {
      providers.add(AuthProvider.apple);
    }

    providers.add(AuthProvider.google);
    return providers;
  }
}

final authServiceProvider = Provider<AuthService>((_) => const AuthService());

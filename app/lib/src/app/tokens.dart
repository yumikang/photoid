/// PhotoID 디자인 토큰 (Pencil `photoid.pen` 변수에서 추출).
///
/// - 이 파일은 **정적 상수만** 노출한다. 위젯/런타임 상태를 포함하지 않는다.
/// - 색·여백·라운드는 Pencil 디자인 시스템과 1:1 매핑이다. 값 변경 시 Pencil
///   쪽도 함께 업데이트해야 한다 (SSOT: Pencil 변수).
/// - 이 토큰을 직접 참조해도 되지만, 가능하면 `ThemeData` 를 거쳐서
///   `Theme.of(context).colorScheme.primary` 와 같은 의미론적 접근을 권장.
library;

import 'package:flutter/material.dart';

/// Pencil 변수 → Flutter 상수 매핑.
///
/// 사용 예:
/// ```dart
/// Container(color: AppColors.surfacePrimary)
/// ```
class AppColors {
  const AppColors._();

  // ── Accent ────────────────────────────────────────────────
  static const Color accentPrimary = Color(0xFF0066FF);

  // ── Foreground ────────────────────────────────────────────
  static const Color foregroundPrimary = Color(0xFF1A1A1A);
  static const Color foregroundSecondary = Color(0xFF666666);
  static const Color foregroundMuted = Color(0xFF999999);
  static const Color foregroundInverse = Color(0xFFFFFFFF);

  // ── Surface ───────────────────────────────────────────────
  static const Color surfacePrimary = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = Color(0xFFF7F7F7);
  static const Color surfaceInverse = Color(0xFF1A1A1A);

  // ── Background (카테고리성 배경) ──────────────────────────
  static const Color bgWhite = Color(0xFFFFFFFF);
  static const Color bgSkyblue = Color(0xFFB3D9FF);
  static const Color bgBlue = Color(0xFF4A90E2);
  static const Color bgGray = Color(0xFFD3D3D3);
  static const Color bgBeige = Color(0xFFF5F0E1);
}

/// 코너 라운드 규격.
///
/// Material 3의 shape scale 과 유사하지만, Pencil 디자인에서 실측된 값이다.
class AppRadius {
  const AppRadius._();

  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
}

/// 8pt 그리드 기반 spacing 스케일.
///
/// 4 (xs) → 32 (xxxl) 범위. 그 이상은 피처별 로컬 상수 사용을 권장.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 28.0;
  static const double xxxl = 32.0;
}

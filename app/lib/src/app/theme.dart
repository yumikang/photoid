/// PhotoID 테마 정의.
///
/// - Material 3 기반. 토큰(AppColors)을 `ColorScheme` 에 주입해 위젯이
///   `Theme.of(context).colorScheme.*` 로 접근할 수 있게 한다.
/// - 타이포는 **Inter**. `google_fonts` 의 `interTextTheme` 으로 전체
///   `TextTheme` 을 생성 후 `foregroundPrimary` 로 기본 색을 고정한다.
/// - 런타임 네트워크 폰트 다운로드는 `main.dart` 에서 비활성화한다
///   (`GoogleFonts.config.allowRuntimeFetching = false`). 이 경우 pubspec
///   에 번들된 Inter 폰트 애셋이 있으면 그것을 사용하고, 없으면 시스템
///   폰트로 폴백한다 (크래시 없음).
/// - 다크 모드는 surfaceInverse 를 배경으로 사용하는 단순 반전 팔레트.
///   추후 Pencil 쪽 다크 토큰이 확정되면 교체 필요.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

// ── 내부 헬퍼 ────────────────────────────────────────────────

/// 버튼 공통 스타일 팩토리. radius = 12, Inter 16/600.
///
/// `FilledButton` / `OutlinedButton` / `TextButton` 세 곳에서 동일한
/// 타이포·높이·패딩을 공유하도록 한 곳으로 모은다.
ButtonStyle _baseButtonStyle({required Color foreground}) {
  return ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    ),
    textStyle: WidgetStatePropertyAll(
      GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: foreground,
      ),
    ),
  );
}

TextTheme _buildTextTheme(Color onSurface, Color onSurfaceMuted) {
  // Inter 기반 Material3 text theme 에 토큰 색을 씌운다.
  //
  // Pencil 에서 실측된 주요 크기:
  //   36 (display/large title) / 18 (title) / 16 (body) / 15 (body sm) / 14 (label)
  // → Material 3 슬롯에 다음과 같이 매핑.
  final base = GoogleFonts.interTextTheme();
  return base
      .copyWith(
        displayLarge: base.displayLarge?.copyWith(
          fontSize: 36,
          fontWeight: FontWeight.w700,
          height: 1.15,
          letterSpacing: -0.5,
          color: onSurface,
        ),
        displayMedium: base.displayMedium?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: onSurface,
        ),
        headlineLarge: base.headlineLarge?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
        headlineMedium: base.headlineMedium?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
        titleLarge: base.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          height: 1.35,
          color: onSurface,
        ),
        titleMedium: base.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
        bodyLarge: base.bodyLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          height: 1.5,
          color: onSurface,
        ),
        bodyMedium: base.bodyMedium?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          height: 1.5,
          color: onSurface,
        ),
        bodySmall: base.bodySmall?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          height: 1.45,
          color: onSurfaceMuted,
        ),
        labelLarge: base.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
        labelMedium: base.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: onSurface,
        ),
        labelSmall: base.labelSmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: onSurfaceMuted,
        ),
      )
      .apply(
        bodyColor: onSurface,
        displayColor: onSurface,
      );
}

// ── Light ────────────────────────────────────────────────────

ColorScheme _lightColorScheme() {
  return const ColorScheme(
    brightness: Brightness.light,
    // 액션/포커스 컬러.
    primary: AppColors.accentPrimary,
    onPrimary: AppColors.foregroundInverse,
    primaryContainer: AppColors.bgSkyblue,
    onPrimaryContainer: AppColors.foregroundPrimary,

    // 보조 (브랜드 서브).
    secondary: AppColors.bgBlue,
    onSecondary: AppColors.foregroundInverse,
    secondaryContainer: AppColors.bgSkyblue,
    onSecondaryContainer: AppColors.foregroundPrimary,

    // 테르셔리 (악센트 배경 예: 베이지).
    tertiary: AppColors.bgBeige,
    onTertiary: AppColors.foregroundPrimary,
    tertiaryContainer: AppColors.bgBeige,
    onTertiaryContainer: AppColors.foregroundPrimary,

    // 에러 - Pencil 토큰에 없으므로 Material 기본값 사용.
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF410002),

    // 서피스.
    surface: AppColors.surfacePrimary,
    onSurface: AppColors.foregroundPrimary,
    onSurfaceVariant: AppColors.foregroundSecondary,
    surfaceContainerLowest: AppColors.surfacePrimary,
    surfaceContainerLow: AppColors.surfacePrimary,
    surfaceContainer: AppColors.surfaceSecondary,
    surfaceContainerHigh: AppColors.surfaceSecondary,
    surfaceContainerHighest: AppColors.surfaceSecondary,

    outline: AppColors.bgGray,
    outlineVariant: AppColors.surfaceSecondary,

    // 인버스 (스낵바 등).
    inverseSurface: AppColors.surfaceInverse,
    onInverseSurface: AppColors.foregroundInverse,
    inversePrimary: AppColors.bgSkyblue,

    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: AppColors.accentPrimary,
  );
}

ThemeData buildLightTheme() {
  final cs = _lightColorScheme();
  final textTheme = _buildTextTheme(
    AppColors.foregroundPrimary,
    AppColors.foregroundMuted,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: AppColors.surfacePrimary,
    canvasColor: AppColors.surfacePrimary,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    textTheme: textTheme,
    primaryTextTheme: textTheme,

    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.surfacePrimary,
      foregroundColor: AppColors.foregroundPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
      iconTheme: const IconThemeData(color: AppColors.foregroundPrimary),
    ),

    cardTheme: CardThemeData(
      color: AppColors.surfacePrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.surfaceSecondary),
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: _baseButtonStyle(foreground: AppColors.foregroundInverse).merge(
        const ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(AppColors.accentPrimary),
          foregroundColor: WidgetStatePropertyAll(AppColors.foregroundInverse),
        ),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: _baseButtonStyle(foreground: AppColors.foregroundPrimary).merge(
        const ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(AppColors.foregroundPrimary),
          side: WidgetStatePropertyAll(
            BorderSide(color: AppColors.bgGray),
          ),
        ),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: _baseButtonStyle(foreground: AppColors.accentPrimary).merge(
        const ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(AppColors.accentPrimary),
        ),
      ),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceSecondary,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.foregroundMuted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.accentPrimary, width: 2),
      ),
    ),

    dividerTheme: const DividerThemeData(
      color: AppColors.surfaceSecondary,
      thickness: 1,
      space: 1,
    ),

    iconTheme: const IconThemeData(
      color: AppColors.foregroundPrimary,
      size: 24,
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceInverse,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: AppColors.foregroundInverse,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

// ── Dark ─────────────────────────────────────────────────────

ColorScheme _darkColorScheme() {
  return const ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.accentPrimary,
    onPrimary: AppColors.foregroundInverse,
    primaryContainer: AppColors.bgBlue,
    onPrimaryContainer: AppColors.foregroundInverse,

    secondary: AppColors.bgSkyblue,
    onSecondary: AppColors.foregroundPrimary,
    secondaryContainer: AppColors.bgBlue,
    onSecondaryContainer: AppColors.foregroundInverse,

    tertiary: AppColors.bgBeige,
    onTertiary: AppColors.foregroundPrimary,
    tertiaryContainer: AppColors.bgBeige,
    onTertiaryContainer: AppColors.foregroundPrimary,

    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),

    // 다크에서 surface == surfaceInverse(1A1A1A).
    surface: AppColors.surfaceInverse,
    onSurface: AppColors.foregroundInverse,
    onSurfaceVariant: AppColors.foregroundMuted,
    surfaceContainerLowest: Color(0xFF0F0F0F),
    surfaceContainerLow: Color(0xFF161616),
    surfaceContainer: AppColors.surfaceInverse,
    surfaceContainerHigh: Color(0xFF242424),
    surfaceContainerHighest: Color(0xFF2E2E2E),

    outline: Color(0xFF3A3A3A),
    outlineVariant: Color(0xFF2A2A2A),

    inverseSurface: AppColors.surfacePrimary,
    onInverseSurface: AppColors.foregroundPrimary,
    inversePrimary: AppColors.bgBlue,

    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: AppColors.accentPrimary,
  );
}

ThemeData buildDarkTheme() {
  final cs = _darkColorScheme();
  final textTheme = _buildTextTheme(
    AppColors.foregroundInverse,
    AppColors.foregroundMuted,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: AppColors.surfaceInverse,
    canvasColor: AppColors.surfaceInverse,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    textTheme: textTheme,
    primaryTextTheme: textTheme,

    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.surfaceInverse,
      foregroundColor: AppColors.foregroundInverse,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
      iconTheme: const IconThemeData(color: AppColors.foregroundInverse),
    ),

    cardTheme: CardThemeData(
      color: cs.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: cs.outlineVariant),
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: _baseButtonStyle(foreground: AppColors.foregroundInverse).merge(
        const ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(AppColors.accentPrimary),
          foregroundColor: WidgetStatePropertyAll(AppColors.foregroundInverse),
        ),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: _baseButtonStyle(foreground: AppColors.foregroundInverse).merge(
        ButtonStyle(
          foregroundColor:
              const WidgetStatePropertyAll(AppColors.foregroundInverse),
          side: WidgetStatePropertyAll(BorderSide(color: cs.outline)),
        ),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: _baseButtonStyle(foreground: cs.primary).merge(
        ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(cs.primary),
        ),
      ),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cs.surfaceContainerHigh,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.foregroundMuted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.accentPrimary, width: 2),
      ),
    ),

    dividerTheme: DividerThemeData(
      color: cs.outlineVariant,
      thickness: 1,
      space: 1,
    ),

    iconTheme: const IconThemeData(
      color: AppColors.foregroundInverse,
      size: 24,
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfacePrimary,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: AppColors.foregroundPrimary,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

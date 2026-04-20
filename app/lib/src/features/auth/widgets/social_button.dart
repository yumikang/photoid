import 'package:flutter/material.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../app/tokens.dart';
import '../models/auth_user.dart';

/// 공급자별 소셜 로그인 버튼.
///
/// 브랜드 가이드(2026) 준수:
/// - Kakao: `#FEE500` 배경, `#191919` 텍스트/로고. "카카오로 시작" 문구.
///   https://developers.kakao.com/docs/latest/ko/kakaologin/design-guide
/// - LINE: `#06C755` 배경, 흰색 텍스트/로고.
///   https://developers.line.biz/en/docs/line-login/login-button/
/// - Apple: iOS/macOS 에서는 [SignInWithAppleButton] 위젯을 사용해
///   Apple HIG (Sign in with Apple) 의 공식 픽셀 규격을 자동으로 맞춘다.
///   https://developers.apple.com/design/human-interface-guidelines/sign-in-with-apple
/// - Google: 흰색 배경 + `#E5E5E5` 1px 테두리 + Google 다색 로고 + 회색 텍스트.
///   https://developers.google.com/identity/branding-guidelines
///
/// 높이는 Pencil "8. Login" 디자인의 52pt 를 따른다.
class SocialButton extends StatelessWidget {
  const SocialButton({
    super.key,
    required this.provider,
    required this.isLoading,
    required this.disabled,
    required this.onPressed,
  });

  final AuthProvider provider;
  final bool isLoading;
  final bool disabled;
  final VoidCallback onPressed;

  static const double _height = 52;
  static const double _radius = AppRadius.md; // 12

  @override
  Widget build(BuildContext context) {
    // Apple 은 공식 위젯을 사용한다. HIG 가 요구하는 로고·여백·폰트가
    // 이미 규격화돼 있어, 커스텀 버튼으로 복제하면 리젝 리스크가 있다.
    if (provider == AuthProvider.apple) {
      return _AppleButton(
        height: _height,
        radius: _radius,
        enabled: !disabled && !isLoading,
        isLoading: isLoading,
        onPressed: onPressed,
      );
    }

    final spec = _specFor(provider);
    return SizedBox(
      height: _height,
      child: Semantics(
        button: true,
        label: spec.semanticLabel,
        child: Material(
          color: spec.background,
          borderRadius: BorderRadius.circular(_radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(_radius),
            onTap: (disabled || isLoading) ? null : onPressed,
            child: Ink(
              decoration: BoxDecoration(
                color: (disabled || isLoading)
                    ? spec.background.withValues(alpha: 0.5)
                    : spec.background,
                borderRadius: BorderRadius.circular(_radius),
                border: spec.borderColor != null
                    ? Border.all(color: spec.borderColor!, width: 1)
                    : null,
              ),
              child: Center(
                child: isLoading
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor:
                              AlwaysStoppedAnimation(spec.foreground),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _BrandGlyph(provider: provider, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            spec.label,
                            style: TextStyle(
                              color: spec.foreground,
                              fontFamily: 'Inter',
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  _ButtonSpec _specFor(AuthProvider p) {
    switch (p) {
      case AuthProvider.kakao:
        return const _ButtonSpec(
          label: '카카오로 시작',
          semanticLabel: '카카오로 로그인',
          background: Color(0xFFFEE500),
          foreground: Color(0xFF191919),
        );
      case AuthProvider.line:
        return const _ButtonSpec(
          label: 'LINEで始める',
          semanticLabel: 'LINEでログイン',
          background: Color(0xFF06C755),
          foreground: Colors.white,
        );
      case AuthProvider.google:
        return const _ButtonSpec(
          label: 'Google로 계속',
          semanticLabel: 'Google로 로그인',
          background: AppColors.surfacePrimary,
          foreground: Color(0xFF3C4043),
          borderColor: Color(0xFFE5E5E5),
        );
      case AuthProvider.apple:
        // Apple 은 위에서 분기 처리.
        return const _ButtonSpec(
          label: 'Apple로 계속',
          semanticLabel: 'Apple로 로그인',
          background: Colors.black,
          foreground: Colors.white,
        );
    }
  }
}

class _ButtonSpec {
  const _ButtonSpec({
    required this.label,
    required this.semanticLabel,
    required this.background,
    required this.foreground,
    this.borderColor,
  });

  final String label;
  final String semanticLabel;
  final Color background;
  final Color foreground;
  final Color? borderColor;
}

/// 브랜드 로고 글리프. 외부 이미지/폰트 없이 Material 아이콘으로 근사하되
/// Pencil 디자인의 픽토그램 매핑을 유지한다 (kakao→chat, line→chat,
/// google→globe).
class _BrandGlyph extends StatelessWidget {
  const _BrandGlyph({required this.provider, required this.size});

  final AuthProvider provider;
  final double size;

  @override
  Widget build(BuildContext context) {
    switch (provider) {
      case AuthProvider.kakao:
        return Icon(
          Icons.chat_bubble,
          size: size,
          color: const Color(0xFF191919),
          semanticLabel: 'Kakao',
        );
      case AuthProvider.line:
        return Icon(
          Icons.chat,
          size: size,
          color: Colors.white,
          semanticLabel: 'LINE',
        );
      case AuthProvider.google:
        return _GoogleGlyph(size: size);
      case AuthProvider.apple:
        return Icon(
          Icons.apple,
          size: size,
          color: Colors.white,
          semanticLabel: 'Apple',
        );
    }
  }
}

/// 구글 브랜드 컬러 4색을 재현한 경량 글리프.
/// 공식 로고 에셋이 아직 프로젝트에 포함되지 않았으므로 커스텀 페인팅으로
/// 근사한다. 에셋이 추가되면 `Image.asset` 로 교체한다.
class _GoogleGlyph extends StatelessWidget {
  const _GoogleGlyph({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Google',
      child: CustomPaint(
        size: Size.square(size),
        painter: _GoogleGlyphPainter(),
        child: SizedBox.square(dimension: size),
      ),
    );
  }
}

class _GoogleGlyphPainter extends CustomPainter {
  static const _blue = Color(0xFF4285F4);
  static const _red = Color(0xFFEA4335);
  static const _yellow = Color(0xFFFBBC05);
  static const _green = Color(0xFF34A853);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.shortestSide / 2;

    // 4분할 컬러 링으로 단순화 (오피셜 로고 에셋 교체 전까지의 플레이스홀더).
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.18
      ..strokeCap = StrokeCap.butt;

    const starts = [0.0, 1.5708, 3.1416, 4.7124]; // 0, 90, 180, 270°
    const colors = [_red, _yellow, _green, _blue];
    for (var i = 0; i < 4; i++) {
      paint.color = colors[i];
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.7),
        starts[i],
        1.5708,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Apple HIG 공식 위젯 래퍼. 높이/모서리/로고를 가이드라인에 맞춘다.
class _AppleButton extends StatelessWidget {
  const _AppleButton({
    required this.height,
    required this.radius,
    required this.enabled,
    required this.isLoading,
    required this.onPressed,
  });

  final double height;
  final double radius;
  final bool enabled;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: IgnorePointer(
          ignoring: !enabled,
          child: isLoading
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(radius),
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    ),
                  ),
                )
              : SignInWithAppleButton(
                  onPressed: onPressed,
                  height: height,
                  borderRadius: BorderRadius.circular(radius),
                  style: SignInWithAppleButtonStyle.black,
                  text: 'Apple로 계속',
                ),
        ),
      ),
    );
  }
}

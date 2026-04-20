import 'package:flutter/material.dart';

/// AI 처리 중 전체화면 오버레이. Pencil "5. Processing" 디자인 적용.
///
/// - 반투명 surface-inverse(#1A1A1A) 배경
/// - 중앙 surface-primary(#FFFFFF) 카드 (rounded 16)
/// - accent-primary(#0066FF) 스피너 + 상태 텍스트 + 서브 텍스트
/// - 선택적 취소 버튼 ([onCancel] 제공 시 노출)
///
/// 사용자 관점에서 "멈춘 것 같은" 인상을 줄이기 위해
/// liveRegion + 적극적 시각 피드백을 제공한다.
class ProcessingIndicator extends StatelessWidget {
  const ProcessingIndicator({
    super.key,
    this.message = '인쇄용 사진 준비 중...',
    this.subMessage = '잠시만 기다려주세요',
    this.onCancel,
  });

  final String message;
  final String subMessage;
  final VoidCallback? onCancel;

  // TODO(tokens): `tokens.dart` 도입 시 치환.
  static const _accentPrimary = Color(0xFF0066FF);
  static const _surfacePrimary = Color(0xFFFFFFFF);
  static const _surfaceInverse = Color(0xFF1A1A1A);
  static const _fgPrimary = Color(0xFF1A1A1A);
  static const _fgMuted = Color(0xFF666666);

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Semantics(
        label: message,
        liveRegion: true,
        child: ColoredBox(
          color: _surfaceInverse.withValues(alpha: 0.55),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 32,
                ),
                decoration: BoxDecoration(
                  color: _surfacePrimary,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 64,
                      height: 64,
                      child: CircularProgressIndicator(
                        strokeWidth: 4,
                        // Pencil 디자인: accent-primary color (sweepAngle 270°는
                        // Material indicator 기본 arc 애니메이션으로 근사).
                        valueColor: AlwaysStoppedAnimation(_accentPrimary),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      // TODO(fonts): google_fonts 도입 시 Inter 600으로 교체.
                      style: const TextStyle(
                        color: _fgPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subMessage,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _fgMuted,
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        fontFamily: 'Inter',
                      ),
                    ),
                    if (onCancel != null) ...[
                      const SizedBox(height: 24),
                      TextButton(
                        onPressed: onCancel,
                        style: TextButton.styleFrom(
                          foregroundColor: _fgMuted,
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            fontFamily: 'Inter',
                          ),
                        ),
                        child: const Text('취소'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

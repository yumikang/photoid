import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/tokens.dart';
import '../services/angle_validator.dart';

/// 측면 각도 경고 배너.
///
/// 디자인:
///   - 배경: amber 50  (#FFF4E5)
///   - 테두리: amber 500 (#F59E0B)
///   - 아이콘: Lucide alertTriangle
///   - 텍스트: 제목(bold) + 설명 + 액션 2~3개 (진행 / 다시 선택 / 다시 촬영)
///
/// WCAG:
///   - Semantics live region 으로 진입 즉시 보조공학이 읽도록 함.
///   - 버튼은 44×44 minimum hit target.
class AngleWarningBanner extends StatelessWidget {
  const AngleWarningBanner({
    super.key,
    required this.result,
    required this.onProceed,
    required this.onReselect,
    this.onRetake,
  });

  /// 경고 내용. `hasWarning == true` 가정.
  final AngleValidationResult result;

  /// "그래도 진행" 탭 — 배너 닫고 AI 보정 실행.
  final VoidCallback onProceed;

  /// "다시 선택" 탭 — spec_select 또는 gallery로 back.
  final VoidCallback onReselect;

  /// "다시 촬영" 탭 — 카메라 경로 진입 시에만 non-null. /camera로 이동.
  final VoidCallback? onRetake;

  // amber 색상은 토큰에 정의되지 않아 로컬 상수로 정의.
  // 디자인 토큰 확장 시 AppColors.warningSurface/border로 이관 예정.
  static const Color _warningBg = Color(0xFFFFF4E5);
  static const Color _warningBorder = Color(0xFFF59E0B);
  static const Color _warningIcon = Color(0xFFB45309);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      label: '경고: ${result.title}. ${result.userMessage}',
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _warningBg,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: _warningBorder, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  LucideIcons.triangleAlert,
                  color: _warningIcon,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.title,
                        style: const TextStyle(
                          color: AppColors.foregroundPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        result.userMessage,
                        style: const TextStyle(
                          color: AppColors.foregroundSecondary,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if (onRetake != null)
                  _BannerActionButton(
                    label: '다시 촬영',
                    onTap: onRetake!,
                    primary: false,
                  ),
                _BannerActionButton(
                  label: '다시 선택',
                  onTap: onReselect,
                  primary: false,
                ),
                _BannerActionButton(
                  label: '그래도 진행',
                  onTap: onProceed,
                  primary: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerActionButton extends StatelessWidget {
  const _BannerActionButton({
    required this.label,
    required this.onTap,
    required this.primary,
  });

  final String label;
  final VoidCallback onTap;

  /// primary=true → filled amber, false → outlined.
  final bool primary;

  @override
  Widget build(BuildContext context) {
    if (primary) {
      return SizedBox(
        height: 40,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AngleWarningBanner._warningBorder,
            foregroundColor: AppColors.foregroundInverse,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          onPressed: onTap,
          child: Text(label),
        ),
      );
    }
    return SizedBox(
      height: 40,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: const BorderSide(
            color: AngleWarningBanner._warningBorder,
            width: 1.2,
          ),
          foregroundColor: AngleWarningBanner._warningIcon,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        onPressed: onTap,
        child: Text(label),
      ),
    );
  }
}

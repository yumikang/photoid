import 'package:flutter/material.dart';

import '../../../app/tokens.dart';

/// Pencil "8. Login" 상단 히어로 영역.
///
/// - 80x80 라운드 20 로고 박스 (`surface-secondary`) + 36pt 카메라 아이콘
/// - 서비스명 "PhotoID" (24pt / 700)
/// - 서브 카피 "간편하게 시작하세요" (15pt / 400, `foreground-secondary`)
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: AppColors.surfaceSecondary,
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: const Icon(
            Icons.camera_alt_rounded,
            size: 36,
            color: AppColors.accentPrimary,
            semanticLabel: 'PhotoID',
          ),
        ),
        const SizedBox(height: AppSpacing.xxxl),
        const Text(
          'PhotoID',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.foregroundPrimary,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          '간편하게 시작하세요',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: FontWeight.w400,
            color: AppColors.foregroundSecondary,
          ),
        ),
      ],
    );
  }
}

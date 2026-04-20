import 'package:flutter/material.dart';

import '../../../app/tokens.dart';

/// Pencil "terms8" 하단 고지.
class LegalNotice extends StatelessWidget {
  const LegalNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      '계속하면 서비스 이용약관 및\n개인정보처리방침에 동의하게 됩니다',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.foregroundMuted,
        height: 1.5,
      ),
    );
  }
}
